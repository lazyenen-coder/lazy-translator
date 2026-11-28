import Foundation

/// Two nonoverlapping regions with a margin at the midpoint for the PiP window.
public enum CaptureRegion: String, Codable, CaseIterable {
    case top, bottom, custom

    public func crop(in extent: CGRect) -> CGRect {
        CGRect(x: extent.minX,
               y: self == .top ? extent.minY + extent.height * 0.52 : extent.minY,
               width: extent.width, height: extent.height * 0.48)
    }
}
