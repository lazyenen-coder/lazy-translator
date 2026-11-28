import UIKit
import CoreText

enum SubtitleRenderer {
    static let size = CGSize(width: 960, height: 440)

    // Core Text wraps Thai and paginates at the requested size instead of shrinking it.
    static func pages(text: String, fontSize: CGFloat) -> [String] {
        guard !text.isEmpty else { return [] }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        let attributed = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: fontSize, weight: .semibold), .paragraphStyle: paragraph])
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        let path = CGPath(rect: CGRect(x: 0, y: 0, width: 880, height: 344), transform: nil)
        var offset = 0
        var result: [String] = []
        while offset < attributed.length, result.count < 12 {
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: offset, length: 0), path, nil)
            let range = CTFrameGetVisibleStringRange(frame)
            guard range.length > 0 else { break }
            result.append((text as NSString).substring(with: NSRange(location: offset, length: range.length)))
            offset += range.length
        }
        return result
    }

    static func image(text: String, fontSize: CGFloat, page: Int, count: Int, placeholder: Bool) -> CGImage? {
        let format = UIGraphicsImageRendererFormat(); format.scale = 1; format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor(red: 0.035, green: 0.05, blue: 0.09, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center; paragraph.lineBreakMode = .byWordWrapping
            let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: placeholder ? 42 : fontSize, weight: .semibold),
                .foregroundColor: placeholder ? UIColor.lightGray : UIColor.white, .paragraphStyle: paragraph]
            let measured = (text as NSString).boundingRect(with: CGSize(width: 880, height: 344),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attributes, context: nil)
            (text as NSString).draw(in: CGRect(x: 40, y: 40 + max(0, (344 - measured.height) / 2), width: 880, height: 344), withAttributes: attributes)
            if count > 1 {
                let label = "\(page + 1) / \(count)"
                (label as NSString).draw(in: CGRect(x: 420, y: 402, width: 120, height: 28), withAttributes: [.font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.systemMint, .paragraphStyle: paragraph])
            }
        }.cgImage
    }
}
