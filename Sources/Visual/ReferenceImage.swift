import UIKit
import ImageIO

enum ReferenceImage {
    enum Failure: LocalizedError {
        case invalid, mismatch
        var errorDescription: String? {
            switch self {
            case .invalid: return "อ่านรูปไม่ได้หรือรูปใหญ่เกินไป ลองใช้ภาพหน้าจอปกติไม่เกิน 30 MB"
            case .mismatch: return "สัดส่วนรูปไม่ตรงหน้าจอ ใช้ภาพหน้าจอเต็มจอจาก iPhone เครื่องนี้ ไม่ครอป และหมุนเครื่องให้ตรงกับรูปก่อนเปิดหน้าปรับกรอบ"
            }
        }
    }
    // Data and decoded thumbnail live in RAM only; no image or photo identifier is written.
    static func decode(_ data: Data, screen: CGSize) throws -> UIImage {
        guard data.count <= 30_000_000,
              let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= 16000, height <= 16000, width * height <= 80_000_000 else { throw Failure.invalid }
        let orientation = (properties[kCGImagePropertyOrientation] as? Int) ?? 1
        let rotated = (5...8).contains(orientation)
        let dimensions = CGSize(width: CGFloat(rotated ? height : width), height: CGFloat(rotated ? width : height))
        guard ReferenceGeometry.matchesScreen(image: dimensions, screen: screen) else { throw Failure.mismatch }
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1600,
            kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { throw Failure.invalid }
        return UIImage(cgImage: thumbnail)
    }
}
