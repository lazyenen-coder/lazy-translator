import XCTest
import OCRCore
@testable import VisualTransport

final class LoopbackTests: XCTestCase {
    func testEncryptedFrameTravelsOnlyThroughLoopback() throws {
        let server = LoopbackFrameServer()
        let sender = LoopbackFrameSender()
        let received = expectation(description: "Authenticated in-memory frame received")
        let session = UUID()
        let key = Data(repeating: 19, count: 32) // Synthetic test key, never a runtime credential.
        let packet = VisualPacket(session: session, sequence: 1, captured: Date(),
            jpeg: Data([0xff,0xd8,0xff,0xd9]), blocks: [])
        var timer: Timer?
        var delivered = false
        defer { timer?.invalidate(); sender.stop(); server.stop() }
        try server.start(session: session, key: key, ready: { port in
            timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
                sender.offer(packet, port: port, key: key)
            }
        }, frame: { result in
            guard !delivered else { return }
            delivered = true
            timer?.invalidate()
            XCTAssertEqual(result.session, session)
            XCTAssertEqual(result.jpeg, packet.jpeg)
            received.fulfill()
        }, failed: { message in XCTFail(message) })
        wait(for: [received], timeout: 10)
    }
}
