import XCTest
@testable import OCRCore

final class OverlayGeometryTests: XCTestCase {
    func testGrowsAroundOriginalAnchorWithoutChangingCanvas() {
        let canvas = CGSize(width: 960, height: 540)
        let anchor = CGRect(x: 420, y: 400, width: 120, height: 20)
        let box = OverlayGeometry.expanded(anchor: anchor, content: CGSize(width: 300, height: 60), canvas: canvas)
        XCTAssertEqual(box.size, CGSize(width: 312, height: 72))
        XCTAssertEqual(box.midX, anchor.midX)
        XCTAssertEqual(box.midY, anchor.midY)
        XCTAssertTrue(CGRect(origin: .zero, size: canvas).contains(box))
    }
    func testBottomAndSideEdgesKeepBackgroundOnScreen() {
        let canvas = CGSize(width: 200, height: 100)
        let box = OverlayGeometry.expanded(anchor: CGRect(x: 180, y: 90, width: 20, height: 10),
            content: CGSize(width: 500, height: 300), canvas: canvas)
        XCTAssertEqual(box, CGRect(origin: .zero, size: canvas))
        XCTAssertEqual(OverlayGeometry.expanded(anchor: .zero, content: .zero, canvas: .zero), .zero)
    }
}
