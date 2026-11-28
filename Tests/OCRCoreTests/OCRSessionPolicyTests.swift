import XCTest
@testable import OCRCore

final class OCRSessionPolicyTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1000)
    func testSystemPickerDelayDoesNotInvalidatePreparedSession() {
        XCTAssertNil(OCRSessionPolicy.rejection(running: true, updated: now.addingTimeInterval(-30), now: now, starting: true))
        XCTAssertEqual(OCRSessionPolicy.rejection(running: true, updated: now.addingTimeInterval(-121), now: now, starting: true), "PREPARE_EXPIRED")
    }
    func testExplicitStopIsNeverBypassedByGrace() {
        XCTAssertEqual(OCRSessionPolicy.rejection(running: false, updated: now, now: now, starting: true), "CONTROL_STOPPED")
        XCTAssertEqual(OCRSessionPolicy.rejection(running: false, updated: now, now: now, starting: false, connectedFor: 1), "CONTROL_STOPPED")
    }
    func testAckGraceThenHeartbeatRequired() {
        XCTAssertNil(OCRSessionPolicy.rejection(running: true, updated: now.addingTimeInterval(-30), now: now, starting: false, connectedFor: 2))
        XCTAssertEqual(OCRSessionPolicy.rejection(running: true, updated: now.addingTimeInterval(-30), now: now, starting: false, connectedFor: 13), "HOST_HEARTBEAT_EXPIRED")
        XCTAssertNil(OCRSessionPolicy.rejection(running: true, updated: now.addingTimeInterval(-2), now: now, starting: false, connectedFor: 60))
    }
    func testInvalidFutureControlIsRejected() {
        XCTAssertEqual(OCRSessionPolicy.rejection(running: true, updated: now.addingTimeInterval(20), now: now, starting: true), "CONTROL_CLOCK_INVALID")
    }
}
