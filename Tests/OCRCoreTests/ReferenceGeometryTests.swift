import XCTest
@testable import OCRCore

final class ReferenceGeometryTests: XCTestCase {
    func testFullScreenshotAtDifferentPixelScaleMatchesScreen() {
        XCTAssertTrue(ReferenceGeometry.matchesScreen(image: CGSize(width: 828, height: 1792), screen: CGSize(width: 414, height: 896)))
        XCTAssertFalse(ReferenceGeometry.matchesScreen(image: CGSize(width: 828, height: 1200), screen: CGSize(width: 414, height: 896)))
        XCTAssertFalse(ReferenceGeometry.matchesScreen(image: CGSize(width: 1792, height: 828), screen: CGSize(width: 414, height: 896)))
    }
    func testLetterboxExcludedFromDragCoordinates() {
        let fit = ReferenceGeometry.aspectFit(screen: CGSize(width: 400, height: 800), canvas: CGSize(width: 300, height: 400))
        XCTAssertEqual(fit, CGRect(x: 50, y: 0, width: 200, height: 400))
        // 20 display points mean 10% of the image, not 6.67% of the whole canvas.
        let moved = CaptureBox.initial.moved(dx: 20 / fit.width, dy: 0)
        XCTAssertEqual(moved.x, 0.1, accuracy: 0.001) // Clamped by existing 90% width.
        XCTAssertEqual(ReferenceGeometry.aspectFit(screen: .zero, canvas: .zero), .zero)
    }
}
