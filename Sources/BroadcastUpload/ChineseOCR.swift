import Vision
import CoreImage
import CryptoKit
import ImageIO
#if VISUAL_TRANSLATION
import UniformTypeIdentifiers
#endif

final class ChineseOCR {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let request = VNRecognizeTextRequest()
    private var lastDigest: Data?
    #if VISUAL_TRANSLATION
    private(set) var visualJPEG: Data?
    private(set) var visualBlocks: [VisualBlock] = []
    private(set) var visualCaptured = Date.distantPast
    #endif
    private(set) var languages: [String] = []
    private(set) var attempts = 0
    private(set) var completed = 0
    private(set) var failures = 0
    private(set) var maximumRequestSeconds: Double = 0
    private(set) var samples = ChineseSampleBank()
    private(set) var frameStatus = "No OCR request completed yet"
    var captureRegion: CaptureRegion = .top
    var captureBox: CaptureBox?
    private let started = ProcessInfo.processInfo.systemUptime
    private(set) var unchangedFrames = 0
    private(set) var revisions = 0
    private(set) var text = ""

    init() throws {
        request.recognitionLevel = .accurate
        request.revision = VNRecognizeTextRequestRevision3
        let supported = try request.supportedRecognitionLanguages()
        languages = ["zh-Hans", "zh-Hant"].filter { supported.contains($0) }
        guard languages.count == 2 else {
            throw NSError(domain: "LazyTranslator.OCR", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Vision does not support both Chinese scripts on this device."])
        }
        request.recognitionLanguages = languages
        request.usesLanguageCorrection = true
        request.preferBackgroundProcessing = true
        request.minimumTextHeight = 0.009
    }

    func recognize(_ buffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) throws {
        let oriented = CIImage(cvPixelBuffer: buffer).oriented(orientation)
        let extent = oriented.extent
        // Fixed at session start. Custom coordinates cover the full upright screen.
        let region: CGRect
        if captureRegion == .custom {
            guard let captureBox, captureBox.isValid else {
                throw NSError(domain: "LazyTranslator.InvalidCaptureBox", code: 1)
            }
            region = captureBox.crop(in: extent).integral.intersection(extent)
        } else { region = captureRegion.crop(in: extent) }
        let cropped = oriented.cropped(to: region)
            .transformed(by: CGAffineTransform(translationX: -region.minX, y: -region.minY))
        let scale = min(1, 1280 / max(region.width, region.height))
        let resized = cropped.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let image = context.createCGImage(resized, from: resized.extent),
              let bytes = image.dataProvider?.data else { return }
        // Hash every byte of the downscaled crop; retain only the digest, never an image.
        let digest = Data(SHA256.hash(data: bytes as Data))
        if digest == lastDigest {
            unchangedFrames += 1
            #if VISUAL_TRANSLATION
            visualCaptured = Date()
            #endif
            return
        }
        attempts += 1
        let requestStarted = ProcessInfo.processInfo.systemUptime
        do {
            try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])
            completed += 1
        } catch {
            failures += 1
            maximumRequestSeconds = max(maximumRequestSeconds, ProcessInfo.processInfo.systemUptime - requestStarted)
            throw error
        }
        maximumRequestSeconds = max(maximumRequestSeconds, ProcessInfo.processInfo.systemUptime - requestStarted)
        lastDigest = digest
        let candidates = (request.results ?? []).compactMap { observation -> (OCRLine, Float)? in
            guard let candidate = observation.topCandidates(1).first, candidate.confidence >= 0.25 else { return nil }
            return (OCRLine(text: candidate.string, box: observation.boundingBox), candidate.confidence)
        }
        let chinese = candidates.filter { ChineseSampleBank.hanCount($0.0.text) > 0 }
        #if VISUAL_TRANSLATION
        let ratio = min(1, 960 / CGFloat(image.width))
        let visualImage = CIImage(cgImage: image).transformed(by: CGAffineTransform(scaleX: ratio, y: ratio))
        let jpegData = NSMutableData()
        if let smaller = context.createCGImage(visualImage, from: visualImage.extent),
           let destination = CGImageDestinationCreateWithData(jpegData, UTType.jpeg.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(destination, smaller,
                [kCGImageDestinationLossyCompressionQuality: 0.65] as CFDictionary)
            if CGImageDestinationFinalize(destination), jpegData.length <= 1_000_000 {
                visualJPEG = jpegData as Data
                visualBlocks = Array(chinese.prefix(40)).map { item in
                    let b = item.0.box
                    return VisualBlock(text: String(item.0.text.prefix(240)), x: Double(b.minX),
                        y: Double(1 - b.maxY), width: Double(b.width), height: Double(b.height))
                }
                visualCaptured = Date()
            }
        }
        #endif
        let count = chinese.reduce(0) { $0 + ChineseSampleBank.hanCount($1.0.text) }
        let weightedConfidence = chinese.reduce(Float(0)) {
            $0 + Float(ChineseSampleBank.hanCount($1.0.text)) * $1.1
        } / Float(max(1, count))
        let output = String(OCRLayout.paragraphs(chinese.map { $0.0 }).prefix(6000))
        if samples.consider(text: output, confidence: weightedConfidence,
                            seconds: Int(ProcessInfo.processInfo.systemUptime - started)) {
            frameStatus = "Chinese candidate retained (accuracy unverified)"
            if output != text { text = output; revisions += 1 }
        } else {
            frameStatus = count > 0 ? "Only short/low-quality Han candidates; earlier Chinese retained" :
                "No Chinese in latest frame; earlier Chinese retained"
        }
    }

    func diagnostic(elapsed: Double) -> String {
        let vision = completed > 0 ? (failures == 0 ? "PASS" : "PARTIAL") : (failures > 0 ? "FAIL" : "NOT_RUN")
        let chinese = samples.samples.isEmpty ? "NOT_CONFIRMED" : "HAN_SAMPLES_FOUND"
        let utc = ISO8601DateFormatter().string(from: Date())
        let header = """
        OCR_PROBE_DONE
        Vision=\(vision) completed=\(completed)/\(attempts) errors=\(failures)
        Chinese=\(chinese) hanFrames=\(samples.hanCandidateFrames) qualified=\(samples.qualifyingFrames) kept=\(samples.samples.count)
        languages=zh-Hans+zh-Hant (enabled)
        skipped=\(unchangedFrames) changes=\(revisions) elapsed=\(Int(elapsed))s maxOCR=\(String(format: "%.1f", maximumRequestSeconds))s
        finishRequested=\(utc)
        No IPC. iOS controls popup timing.
        """
        if samples.samples.isEmpty {
            return header + "\nNo qualifying Chinese sample (>=4 Han, confidence>=0.35). Languages enabled do not prove recognition."
        }
        return header + "\n" + samples.diagnosticSamples()
    }
}
