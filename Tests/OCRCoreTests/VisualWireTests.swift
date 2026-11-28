import XCTest
@testable import OCRCore

final class VisualWireTests: XCTestCase {
    let session = UUID()
    let date = Date(timeIntervalSince1970: 1000)
    let key = Data(repeating: 7, count: 32) // Synthetic fixture only; runtime keys are randomly generated.
    func packet(sequence: Int = 1, date: Date? = nil, blocks: [VisualBlock] = []) -> VisualPacket {
        VisualPacket(session: session, sequence: sequence, captured: date ?? self.date,
                     jpeg: Data([0xff, 0xd8, 0xff, 0xd9]), blocks: blocks)
    }
    func testAuthenticatedRoundTrip() throws {
        let data = try VisualWire.seal(packet(), key: key)
        let decoded = try VisualWire.open(data, key: key, session: session, after: 0, now: date)
        XCTAssertEqual(decoded.sequence, 1)
    }
    func testWrongKeyTamperingAndWrongSessionFail() throws {
        let data = try VisualWire.seal(packet(), key: key)
        XCTAssertThrowsError(try VisualWire.open(data, key: Data(repeating: 8, count: 32), session: session, after: 0, now: date))
        var tampered = data; tampered[tampered.count - 1] ^= 1
        XCTAssertThrowsError(try VisualWire.open(tampered, key: key, session: session, after: 0, now: date))
        XCTAssertThrowsError(try VisualWire.open(data, key: key, session: UUID(), after: 0, now: date))
    }
    func testReplayAndStaleFramesFail() throws {
        let data = try VisualWire.seal(packet(), key: key)
        XCTAssertThrowsError(try VisualWire.open(data, key: key, session: session, after: 1, now: date))
        XCTAssertThrowsError(try VisualWire.open(data, key: key, session: session, after: 0, now: date.addingTimeInterval(9)))
    }
    func testInvalidCoordinatesAndOversizeFail() throws {
        let bad = VisualBlock(text: "中文", x: 0.9, y: 0, width: 0.5, height: 0.1)
        XCTAssertThrowsError(try VisualWire.seal(packet(blocks: [bad]), key: key))
        let huge = VisualPacket(session: session, sequence: 1, captured: date,
                                jpeg: Data([0xff,0xd8]) + Data(repeating: 0, count: 1_000_000), blocks: [])
        XCTAssertThrowsError(try VisualWire.seal(huge, key: key))
    }
}
