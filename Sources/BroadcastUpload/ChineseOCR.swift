import Vision
import CoreImage
import CryptoKit
import ImageIO

final class ChineseOCR {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let request = VNRecognizeTextRequest()
    private var lastDigest: Data?
    private(set) var languages: [String] = []
    private(set) var attempts = 0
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
        // OCR only the top 48% of the upright screen. Keep PiP BELOW halfway.
        let region = CGRect(x: extent.minX, y: extent.minY + extent.height * 0.52,
                            width: extent.width, height: extent.height * 0.48)
        let cropped = oriented.cropped(to: region)
            .transformed(by: CGAffineTransform(translationX: -region.minX, y: -region.minY))
        let scale = min(1, 1280 / max(region.width, region.height))
        let resized = cropped.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let image = context.createCGImage(resized, from: resized.extent),
              let bytes = image.dataProvider?.data else { return }
        // Hash every byte of the downscaled crop; retain only the digest, never an image.
        let digest = Data(SHA256.hash(data: bytes as Data))
        if digest == lastDigest { unchangedFrames += 1; return }
        attempts += 1
        try VNImageRequestHandler(cgImage: image, orientation: .up).perform([request])
        lastDigest = digest
        let lines = (request.results ?? []).compactMap { observation -> OCRLine? in
            guard let candidate = observation.topCandidates(1).first, candidate.confidence >= 0.25 else { return nil }
            return OCRLine(text: candidate.string, box: observation.boundingBox)
        }
        let output = String(OCRLayout.paragraphs(lines).prefix(6000))
        if output != text {
            text = output
            revisions += 1
        }
    }
}
