import XCTest
@testable import OCRCore

final class SubtitleContentTests: XCTestCase {
    func testUsesCurrentTranslationsInReadingOrder() {
        let blocks = [VisualBlock(text: "下", x: 0.1, y: 0.5, width: 0.8, height: 0.1),
                      VisualBlock(text: "上", x: 0.1, y: 0.1, width: 0.8, height: 0.1)]
        let text = SubtitleContent.text(blocks: blocks, translations: ["上": "ข้างบน", "下": "ข้างล่าง", "旧": "ข้อความเก่า"])
        XCTAssertEqual(text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }, ["ข้างบน", "ข้างล่าง"])
        XCTAssertFalse(text.contains("ข้อความเก่า"))
    }
    func testPendingTranslationDoesNotDisplayChineseOrOldTranslation() {
        let blocks = [VisualBlock(text: "新", x: 0, y: 0, width: 1, height: 0.1)]
        XCTAssertEqual(SubtitleContent.text(blocks: blocks, translations: ["旧": "ซับเก่า"]), "")
    }
}
