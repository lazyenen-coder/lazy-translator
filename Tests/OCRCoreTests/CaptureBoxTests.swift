import XCTest
@testable import OCRCore

final class CaptureBoxTests: XCTestCase {
    func testTopLeftNormalizedBoxConvertsToCoreImageCoordinates() {
        let box = CaptureBox(x: 0.2, y: 0.3, width: 0.5, height: 0.2)
        let crop = box.crop(in: CGRect(x: 10, y: 20, width: 100, height: 200))
        XCTAssertEqual(crop.minX, 30, accuracy: 0.001)
        XCTAssertEqual(crop.minY, 120, accuracy: 0.001)
        XCTAssertEqual(crop.width, 50, accuracy: 0.001)
        XCTAssertEqual(crop.height, 40, accuracy: 0.001)
    }
    func testDraggingAndResizingCannotEscapeScreen() {
        let box = CaptureBox.initial
        XCTAssertTrue(box.moved(dx: 99, dy: -99).isValid)
        XCTAssertTrue(box.resized(dw: 99, dh: -99).isValid)
        XCTAssertEqual(box.resized(dw: -99, dh: -99).width, 0.1)
    }
    func testInvalidUntrustedMailboxGeometryIsRejected() {
        XCTAssertFalse(CaptureBox(x: .nan, y: 0, width: 0.5, height: 0.5).isValid)
        XCTAssertFalse(CaptureBox(x: 0.8, y: 0, width: 0.5, height: 0.5).isValid)
        XCTAssertFalse(CaptureBox(x: 0, y: 0, width: 0.01, height: 0.5).isValid)
    }
}
