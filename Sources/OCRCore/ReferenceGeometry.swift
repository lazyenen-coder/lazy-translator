import Foundation

public enum ReferenceGeometry {
    public static func matchesScreen(image: CGSize, screen: CGSize) -> Bool {
        guard image.width > 0, image.height > 0, screen.width > 0, screen.height > 0 else { return false }
        let ratio = image.width / image.height
        let expected = screen.width / screen.height
        return ratio.isFinite && expected.isFinite && abs(ratio / expected - 1) <= 0.015
    }
    public static func aspectFit(screen: CGSize, canvas: CGSize) -> CGRect {
        guard screen.width > 0, screen.height > 0, canvas.width > 0, canvas.height > 0 else { return .zero }
        let scale = min(canvas.width / screen.width, canvas.height / screen.height)
        let size = CGSize(width: screen.width * scale, height: screen.height * scale)
        return CGRect(x: (canvas.width - size.width) / 2, y: (canvas.height - size.height) / 2,
                      width: size.width, height: size.height)
    }
}
