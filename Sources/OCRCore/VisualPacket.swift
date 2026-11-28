import Foundation
import CryptoKit

public struct VisualBlock: Codable, Equatable {
    public let text: String
    public let x: Double
    public let y: Double // Normalized top-left coordinates in the SAME cropped image.
    public let width: Double
    public let height: Double
    public init(text: String, x: Double, y: Double, width: Double, height: Double) {
        self.text = text; self.x = x; self.y = y; self.width = width; self.height = height
    }
}
public struct VisualPacket: Codable {
    public let session: UUID
    public let sequence: Int
    public let captured: Date
    public let jpeg: Data
    public let blocks: [VisualBlock]
    public init(session: UUID, sequence: Int, captured: Date, jpeg: Data, blocks: [VisualBlock]) {
        self.session = session; self.sequence = sequence; self.captured = captured
        self.jpeg = jpeg; self.blocks = blocks
    }
}
public enum VisualWire {
    public static let maximumBytes = 1_500_000
    public enum Failure: Error { case invalid, oversized, stale, replay }
    public static func validate(_ packet: VisualPacket, session: UUID, after: Int, now: Date) throws {
        guard packet.session == session else { throw Failure.invalid }
        guard packet.sequence > after else { throw Failure.replay }
        let age = now.timeIntervalSince(packet.captured)
        guard age >= -5, age <= 8 else { throw Failure.stale }
        guard packet.jpeg.count <= 1_000_000, packet.jpeg.starts(with: [0xff, 0xd8]),
              packet.blocks.count <= 40 else { throw Failure.oversized }
        for block in packet.blocks {
            let values = [block.x, block.y, block.width, block.height]
            guard values.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 1 }),
                  block.width > 0, block.height > 0, block.x + block.width <= 1.001,
                  block.y + block.height <= 1.001, block.text.count <= 240 else { throw Failure.invalid }
        }
    }
    public static func seal(_ packet: VisualPacket, key: Data) throws -> Data {
        guard key.count == 32 else { throw Failure.invalid }
        try validate(packet, session: packet.session, after: -1, now: packet.captured)
        let data = try JSONEncoder().encode(packet)
        guard data.count + 28 <= maximumBytes else { throw Failure.oversized }
        return try ChaChaPoly.seal(data, using: SymmetricKey(data: key),
                                  authenticating: Data(packet.session.uuidString.utf8)).combined
    }
    public static func open(_ data: Data, key: Data, session: UUID, after: Int, now: Date) throws -> VisualPacket {
        guard key.count == 32, data.count <= maximumBytes else { throw Failure.oversized }
        let bytes = try ChaChaPoly.open(ChaChaPoly.SealedBox(combined: data), using: SymmetricKey(data: key),
                                       authenticating: Data(session.uuidString.utf8))
        let packet = try JSONDecoder().decode(VisualPacket.self, from: bytes)
        try validate(packet, session: session, after: after, now: now)
        return packet
    }
}
