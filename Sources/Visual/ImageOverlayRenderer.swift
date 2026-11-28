import UIKit

enum ImageOverlayRenderer {
    static func draw(text: String, anchor: CGRect, canvas: CGSize, scale: Double, bold: Bool,
                     opacity: Double, context: UIGraphicsImageRendererContext) {
        let weight: UIFont.Weight = bold ? .bold : .regular
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        // Preserve the previous fitted layout exactly at 1x with default styling.
        let oldRect = anchor.insetBy(dx: 2, dy: 1)
        var fitted = min(32, max(9, anchor.height * 0.65))
        while fitted > 9 {
            let measured = (text as NSString).boundingRect(with: CGSize(width: oldRect.width, height: 1000),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: UIFont.systemFont(ofSize: fitted, weight: weight), .paragraphStyle: paragraph], context: nil)
            if measured.height <= oldRect.height { break }
            fitted -= 1
        }
        let factor = scale.isFinite ? min(5, max(1, scale)) : 1
        let font = UIFont.systemFont(ofSize: min(132, fitted * CGFloat(factor)), weight: weight)
        var box = anchor
        var textRect = oldRect
        if factor > 1.001 {
            let natural = (text as NSString).size(withAttributes: [.font: font])
            let width = min(max(1, canvas.width - 12), max(anchor.width - 12, ceil(natural.width)))
            let measured = (text as NSString).boundingRect(with: CGSize(width: width, height: 100_000),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: font, .paragraphStyle: paragraph], context: nil)
            box = OverlayGeometry.expanded(anchor: anchor,
                content: CGSize(width: width, height: ceil(measured.height)), canvas: canvas)
            textRect = box.insetBy(dx: 6, dy: 6)
        }
        context.cgContext.saveGState()
        context.cgContext.clip(to: box)
        UIColor(white: 0.04, alpha: CGFloat(min(1, max(0.35, opacity.isFinite ? opacity : 0.94)))).setFill()
        if factor > 1.001 { UIBezierPath(roundedRect: box, cornerRadius: 6).fill() }
        else { context.fill(box) }
        // Clip to the text inset as well, so large Thai glyphs stay inside the expanded box.
        if factor > 1.001 { context.cgContext.clip(to: textRect) }
        (text as NSString).draw(in: textRect, withAttributes: [.font: font,
            .foregroundColor: UIColor.white, .paragraphStyle: paragraph])
        context.cgContext.restoreGState()
    }
}
