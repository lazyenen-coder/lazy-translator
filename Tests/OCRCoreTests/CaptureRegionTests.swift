import XCTest
@testable import OCRCore

final class CaptureRegionTests: XCTestCase {
    func testBottomIncludesEndOfScreenAndExcludesTopPiP() {
        let screen = CGRect(x: 10, y: 20, width: 100, height: 200)
        let bottom = CaptureRegion.bottom.crop(in: screen)
        let top = CaptureRegion.top.crop(in: screen)
        XCTAssertEqual(bottom, CGRect(x: 10, y: 20, width: 100, height: 96))
        XCTAssertEqual(top, CGRect(x: 10, y: 124, width: 100, height: 96))
        XCTAssertFalse(bottom.intersects(top))
        XCTAssertEqual(top.maxY, screen.maxY)
        XCTAssertEqual(bottom.minY, screen.minY)
    }
}
