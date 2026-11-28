import UIKit
import ImageIO
import Combine
import Translation

final class VisualOverlayEngine: ObservableObject {
    @Published var status = "No image frames received yet."
    @Published private(set) var translationStatus = "Prepare Chinese → Thai languages before starting capture."
    @Published private(set) var languagesReady = false
    @Published private(set) var receivedFrames = 0
    @Published private(set) var translatedBlocks = 0
    private let server = LoopbackFrameServer()
    private var activeSession: UUID?
    private var packet: VisualPacket?
    private var sourceImage: CGImage?
    private var translations: [String: String] = [:]
    private var failures: Set<String> = []
    var onRendered: ((CGImage?) -> Void)?

    func start(session: UUID, key: Data, ready: @escaping (UInt16) -> Void) {
        stop()
        activeSession = session
        do {
            try server.start(session: session, key: key, ready: ready, frame: { [weak self] packet in
                self?.accept(packet)
            }, failed: { [weak self] message in self?.status = message })
            status = "Local image channel starting · Thai \(languagesReady ? "ready" : "not prepared")"
        } catch { status = "Local image listener could not start. No image channel is active." }
    }
    func stop() {
        activeSession = nil
        server.stop()
        packet = nil; sourceImage = nil; translations.removeAll(); failures.removeAll()
        receivedFrames = 0; translatedBlocks = 0
        onRendered?(nil)
    }
    func expireIfNeeded() {
        if let packet, Date().timeIntervalSince(packet.captured) > 8 {
            self.packet = nil; sourceImage = nil; onRendered?(nil)
            status = "Image stream stale · no screenshot displayed"
        }
    }
    private func accept(_ packet: VisualPacket) {
        guard packet.session == activeSession,
              let source = CGImageSourceCreateWithData(packet.jpeg as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= 1600, height <= 1600, width * height <= 2_000_000,
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { status = "Image rejected · invalid or oversized JPEG"; return }
        self.packet = packet; sourceImage = image
        receivedFrames += 1
        render()
    }
    private func render() {
        guard let packet, let image = sourceImage else { return }
        let size = CGSize(width: CGFloat(image.width), height: CGFloat(image.height))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1; format.opaque = true
        var rendered = 0
        let output = UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIImage(cgImage: image).draw(in: CGRect(origin: .zero, size: size))
            for block in packet.blocks {
                guard let thai = translations[block.text], !thai.isEmpty else { continue }
                let box = CGRect(x: CGFloat(block.x) * size.width, y: CGFloat(block.y) * size.height,
                                 width: CGFloat(block.width) * size.width, height: CGFloat(block.height) * size.height)
                guard box.width >= 15, box.height >= 8 else { continue }
                context.cgContext.saveGState()
                context.cgContext.clip(to: box)
                UIColor(white: 0.04, alpha: 0.94).setFill()
                context.fill(box)
                let rect = box.insetBy(dx: 2, dy: 1)
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineBreakMode = .byWordWrapping
                var fontSize = min(32, max(9, box.height * 0.65))
                while fontSize > 9 {
                    let measured = (thai as NSString).boundingRect(with: CGSize(width: rect.width, height: 1000),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        attributes: [.font: UIFont.systemFont(ofSize: fontSize), .paragraphStyle: paragraph], context: nil)
                    if measured.height <= rect.height { break }
                    fontSize -= 1
                }
                (thai as NSString).draw(in: rect, withAttributes: [.font: UIFont.systemFont(ofSize: fontSize),
                    .foregroundColor: UIColor.white, .paragraphStyle: paragraph])
                context.cgContext.restoreGState()
                rendered += 1
            }
        }
        translatedBlocks = rendered
        status = "Images \(receivedFrames) · Thai overlays \(rendered)/\(packet.blocks.count)\(languagesReady ? "" : " · prepare languages")"
        onRendered?(output.cgImage)
    }

    @available(iOS 18.0, *)
    @MainActor
    func translateContinuously(using session: TranslationSession) async {
        languagesReady = false
        do {
            let availability = LanguageAvailability()
            let state = await availability.status(from: Locale.Language(identifier: "zh-Hans"), to: Locale.Language(identifier: "th"))
            guard state != .unsupported else {
                translationStatus = "Chinese → Thai is unsupported on this device. Original image only; no external translator is used."
                return
            }
            translationStatus = "Preparing Chinese → Thai. Approve Apple's model download if requested."
            try await session.prepareTranslation()
            languagesReady = true
            translationStatus = "Chinese → Thai models ready on this device"
            while !Task.isCancelled {
                guard activeSession != nil, let current = packet else {
                    try await Task.sleep(nanoseconds: 400_000_000)
                    continue
                }
                let identity = current.session
                let missing = Array(Set(current.blocks.map(\.text))).sorted()
                    .filter { translations[$0] == nil && !failures.contains($0) }
                if missing.isEmpty { try await Task.sleep(nanoseconds: 300_000_000); continue }
                let texts = Array(missing.prefix(16))
                let requests = texts.enumerated().map {
                    TranslationSession.Request(sourceText: $0.element, clientIdentifier: String($0.offset))
                }
                do {
                    let responses = try await session.translations(from: requests)
                    guard activeSession == identity else { continue }
                    if translations.count >= 256 { translations.removeAll(keepingCapacity: true) }
                    for response in responses {
                        guard let id = response.clientIdentifier, let index = Int(id), texts.indices.contains(index) else { continue }
                        translations[texts[index]] = response.targetText
                    }
                    // Apply cached translations only to matching text in the CURRENT image geometry.
                    render()
                } catch is CancellationError { throw CancellationError() }
                catch {
                    guard activeSession == identity else { continue }
                    if failures.count >= 256 { failures.removeAll() }
                    texts.forEach { failures.insert($0) }
                    translationStatus = "Translation request failed; original Chinese remains visible. \(error.localizedDescription)"
                    try await Task.sleep(nanoseconds: 500_000_000)
                }
            }
        } catch is CancellationError { translationStatus = "Translation task paused; prepare languages again if needed." }
        catch { translationStatus = "Translation preparation failed: \(error.localizedDescription)" }
        languagesReady = false
    }
}
