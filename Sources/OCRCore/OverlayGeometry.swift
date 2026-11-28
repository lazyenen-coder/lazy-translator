import Foundation

public enum OverlayGeometry {
    /// Keeps the original anchor while allowing translated text to grow beyond the OCR box.
    /// The source image is never scaled or cropped by this operation.
    public static func expanded(anchor: CGRect, content: CGSize, canvas: CGSize, padding: CGFloat = 6) -> CGRect {
        guard canvas.width > 0, canvas.height > 0,
              [anchor.minX, anchor.minY, anchor.width, anchor.height, content.width, content.height,
               canvas.width, canvas.height, padding].allSatisfy({ $0.isFinite }) else { return .zero }
        let width = min(canvas.width, max(anchor.width, content.width + max(0, padding) * 2))
        let height = min(canvas.height, max(anchor.height, content.height + max(0, padding) * 2))
        return CGRect(x: min(max(0, anchor.midX - width / 2), canvas.width - width),
                      y: min(max(0, anchor.midY - height / 2), canvas.height - height),
                      width: width, height: height)
    }
}
