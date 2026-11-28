import Foundation

public enum SubtitleContent {
    /// Only translations belonging to the current captured frame; never stale subtitles.
    public static func text(blocks: [VisualBlock], translations: [String: String]) -> String {
        let lines = blocks.compactMap { block -> OCRLine? in
            guard let translated = translations[block.text]?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !translated.isEmpty else { return nil }
            return OCRLine(text: translated, box: CGRect(x: block.x, y: 1 - block.y - block.height,
                                                        width: block.width, height: block.height))
        }
        return OCRLayout.paragraphs(lines)
    }
}
