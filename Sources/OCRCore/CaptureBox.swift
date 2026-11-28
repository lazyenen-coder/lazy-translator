import Foundation

/// Normalized coordinates from the top-left of the entire upright screen, not safe area.
public struct CaptureBox: Codable, Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public static let initial = CaptureBox(x: 0.05, y: 0.2, width: 0.9, height: 0.4)
    public var isValid: Bool {
        [x, y, width, height].allSatisfy { $0.isFinite } && x >= 0 && y >= 0 &&
        width >= 0.1 && height >= 0.1 && x + width <= 1.000001 && y + height <= 1.000001
    }
    public func crop(in extent: CGRect) -> CGRect {
        CGRect(x: extent.minX + CGFloat(x) * extent.width,
               y: extent.minY + CGFloat(1 - y - height) * extent.height,
               width: CGFloat(width) * extent.width, height: CGFloat(height) * extent.height)
    }
    public func moved(dx: Double, dy: Double) -> CaptureBox {
        CaptureBox(x: min(max(0, x + dx), 1 - width), y: min(max(0, y + dy), 1 - height), width: width, height: height)
    }
    public func resized(dw: Double, dh: Double) -> CaptureBox {
        CaptureBox(x: x, y: y, width: min(max(0.1, width + dw), 1 - x), height: min(max(0.1, height + dh), 1 - y))
    }
}
