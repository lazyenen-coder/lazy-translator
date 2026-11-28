import Foundation

struct OCRControl: Codable {
    let session: UUID
    var running: Bool
    var updated: Date
    var suppressCapture: Bool
    var captureBox: CaptureBox? = nil // Coordinates only; no screenshots.
    var captureRegion: CaptureRegion? = nil // Fixed when session starts; nil preserves top capture.
    var framePort: UInt16? = nil
    var frameKey: String? = nil // Random per-session key; never displayed/logged or committed.
}

struct OCRPacket: Codable {
    let session: UUID
    let updated: Date
    let groupIdentifier: String
    let state: String
    let text: String
    let attempts: Int
    let completed: Int
    let failures: Int
    let chineseFrames: Int
    let retainedSamples: Int
    let unchangedFrames: Int
    let revisions: Int
    let languages: [String]
}

// Optional, provisioned App Group only. Never transports or persists pixels.
// A single bounded latest-text file replaces the previous one; no history.
final class OCRMailbox {
    let directory: URL
    let groupIdentifier: String
    init?() {
        guard let requested = Bundle.main.object(forInfoDictionaryKey: "OCRAppGroupIdentifier") as? String,
              requested.hasPrefix("group."), !requested.contains("$(") else { return nil }
        let group: String
        if Bundle.main.object(forInfoDictionaryKey: "OCRResolveProvisionedGroup") as? Bool == true {
            guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
                  let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 2_000_000,
                  let data = try? Data(contentsOf: url), let profile = ProvisionedGroup.decodeProfile(data),
                  let resolved = ProvisionedGroup.resolve(requested: requested, profile: profile) else { return nil }
            group = resolved
        } else { group = requested }
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else { return nil }
        groupIdentifier = group
        directory = root.appendingPathComponent("LazyTranslatorOCR", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var excluded = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try excluded.setResourceValues(values)
        } catch { return nil }
    }
    private func read<T: Decodable>(_ type: T.Type, name: String) -> T? {
        let url = directory.appendingPathComponent(name)
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size < 65536, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    private func write<T: Encodable>(_ value: T, name: String) throws {
        let data = try JSONEncoder().encode(value)
        guard data.count < 65536 else { throw CocoaError(.fileWriteOutOfSpace) }
        try data.write(to: directory.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUnlessOpen])
    }
    func control() -> OCRControl? { read(OCRControl.self, name: "control.json") }
    func checkedControl() throws -> OCRControl {
        let url = directory.appendingPathComponent("control.json")
        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 65536 else {
            throw NSError(domain: "OCRMailbox.CONTROL_OVERSIZED", code: 1)
        }
        let data = try Data(contentsOf: url)
        guard data.count < 65536 else {
            throw NSError(domain: "OCRMailbox.CONTROL_OVERSIZED", code: 1)
        }
        do { return try JSONDecoder().decode(OCRControl.self, from: data) }
        catch { throw NSError(domain: "OCRMailbox.CONTROL_SCHEMA_MISMATCH", code: 2) }
    }
    func controlFailure(_ error: Error) -> String {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain, [NSFileReadNoSuchFileError, NSFileNoSuchFileError].contains(error.code) {
            return "CONTROL_MISSING"
        }
        return "CONTROL_READ_FAILED \(error.domain)#\(error.code)"
    }
    func packet() -> OCRPacket? { read(OCRPacket.self, name: "latest-text.json") }
    func send(_ control: OCRControl) throws { try write(control, name: "control.json") }
    func send(_ packet: OCRPacket) throws { try write(packet, name: "latest-text.json") }
    func clearText() { try? FileManager.default.removeItem(at: directory.appendingPathComponent("latest-text.json")) }
}
