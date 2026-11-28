import Foundation

public struct ChineseSample: Equatable {
    public let text: String
    public let hanCount: Int
    public let confidence: Float
    public let seconds: Int
    fileprivate var rank: Double {
        let density = Double(hanCount) / Double(max(1, text.unicodeScalars.count))
        return Double(min(hanCount, 160)) * Double(confidence) * (0.5 + 0.5 * density)
    }
}

// Text only, RAM only. Fixed limits prevent a scrolling screen growing memory indefinitely.
public struct ChineseSampleBank {
    public static let capacity = 6
    public static let characterLimit = 320
    public private(set) var samples: [ChineseSample] = []
    public private(set) var qualifyingFrames = 0
    public private(set) var hanCandidateFrames = 0
    public private(set) var latestChineseText = ""
    public init() {}

    public static func hanCount(_ text: String) -> Int {
        text.unicodeScalars.filter {
            switch $0.value {
            case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF,
                 0x20000...0x2FA1F, 0x30000...0x323AF: return true
            default: return false
            }
        }.count
    }

    @discardableResult
    public mutating func consider(text: String, confidence: Float, seconds: Int) -> Bool {
        let text = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.characterLimit))
        let count = Self.hanCount(text)
        if count > 0 { hanCandidateFrames += 1 }
        // A script/content heuristic, NOT proof of recognition accuracy or semantic Chinese.
        guard count >= 4, confidence.isFinite, confidence >= 0.35 else { return false }
        qualifyingFrames += 1
        latestChineseText = text
        let sample = ChineseSample(text: text, hanCount: count, confidence: min(1, confidence), seconds: seconds)
        let key = OCRLayout.normalized(text)
        if let index = samples.firstIndex(where: { OCRLayout.normalized($0.text) == key }) {
            if sample.rank > samples[index].rank { samples[index] = sample }
        } else { samples.append(sample) }
        samples.sort {
            if $0.rank != $1.rank { return $0.rank > $1.rank }
            return $0.seconds < $1.seconds
        }
        if samples.count > Self.capacity { samples.removeLast(samples.count - Self.capacity) }
        return true
    }

    public func diagnosticSamples(limit: Int = 3, characters: Int = 90) -> String {
        samples.prefix(max(0, limit)).enumerated().map { index, sample in
            "S\(index + 1) @\(sample.seconds)s Han=\(sample.hanCount):\n\(String(sample.text.prefix(max(0, characters))))"
        }.joined(separator: "\n\n")
    }
}
