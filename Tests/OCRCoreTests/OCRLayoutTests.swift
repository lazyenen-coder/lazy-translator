import XCTest
@testable import OCRCore

final class OCRLayoutTests: XCTestCase {
    private func line(_ text: String, _ x: Double, _ y: Double, _ w: Double = 0.7) -> OCRLine {
        OCRLine(text: text, box: CGRect(x: x, y: y, width: w, height: 0.04))
    }
    func testTopToBottomAndParagraphGap() {
        XCTAssertEqual(OCRLayout.paragraphs([line("段落二", 0.1, 0.5), line("第二行", 0.1, 0.84), line("第一行", 0.1, 0.9)]),
                       "第一行\n第二行\n\n段落二")
    }
    func testSameRowLeftToRight() {
        XCTAssertEqual(OCRLayout.paragraphs([line("右", 0.32, 0.8, 0.2), line("左", 0.1, 0.8, 0.2)]), "左 右")
    }
    func testColumnsStayTogether() {
        XCTAssertEqual(OCRLayout.paragraphs([line("右一", 0.6, 0.9, 0.3), line("左二", 0.1, 0.84, 0.3),
                                             line("左一", 0.1, 0.9, 0.3), line("右二", 0.6, 0.84, 0.3)]),
                       "左一\n左二\n\n右一\n右二")
    }
    func testEmptyAndNormalization() {
        XCTAssertEqual(OCRLayout.paragraphs([]), "")
        XCTAssertEqual(OCRLayout.paragraphs([line("  ", 0, 0)]), "")
        XCTAssertEqual(OCRLayout.normalized("你好 \n 世界"), "你好世界")
    }
}
