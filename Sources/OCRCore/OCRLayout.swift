import Foundation
import CoreGraphics

public struct OCRLine {
    public let text: String
    public let box: CGRect // Vision coordinates: origin at bottom left.
    public init(text: String, box: CGRect) { self.text = text; self.box = box }
}

public enum OCRLayout {
    public static func normalized(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping
            .components(separatedBy: .whitespacesAndNewlines).joined()
    }

    // Horizontal Chinese: recursively separate clear column gutters, then rows.
    // Never guesses missing punctuation or merges detected line breaks.
    public static func paragraphs(_ lines: [OCRLine]) -> String {
        let lines = lines.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !lines.isEmpty else { return "" }
        let byX = lines.sorted { $0.box.minX < $1.box.minX }
        var right = byX[0].box.maxX
        for index in 1..<byX.count {
            let next = byX[index]
            if next.box.minX - right > 0.08 {
                return paragraphs(Array(byX[..<index])) + "\n\n" + paragraphs(Array(byX[index...]))
            }
            right = max(right, next.box.maxX)
        }
        var rows: [[OCRLine]] = []
        for line in lines.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last,
               abs(last[0].box.midY - line.box.midY) < min(last[0].box.height, line.box.height) * 0.5 {
                rows[rows.count - 1].append(line)
            } else { rows.append([line]) }
        }
        var output = ""
        var previous: CGRect?
        for row in rows {
            let ordered = row.sorted { $0.box.minX < $1.box.minX }
            let box = ordered.reduce(CGRect.null) { $0.union($1.box) }
            if let previous {
                let gap = previous.minY - box.maxY
                output += gap > max(previous.height, box.height) * 0.8 ? "\n\n" : "\n"
            }
            output += ordered.map(\.text).joined(separator: " ")
            previous = box
        }
        return output
    }
}
