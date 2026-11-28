import UIKit
import AVFoundation

enum BetaFrameRenderer {
    enum Failure: Error { case pixelBuffer, context, format, sampleBuffer }

    // Synthetic frames only; never consumes captured screen content.
    static func makeFrame(at time: CMTime, tick: Int, text: String) throws -> CMSampleBuffer {
        let width = 960
        let height = 540
        var optionalBuffer: CVPixelBuffer?
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:]
        ]
        guard CVPixelBufferCreate(kCFAllocatorDefault, width, height,
                                  kCVPixelFormatType_32BGRA, attributes as CFDictionary,
                                  &optionalBuffer) == kCVReturnSuccess,
              let buffer = optionalBuffer else { throw Failure.pixelBuffer }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer),
                                      width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue |
                                        CGImageAlphaInfo.premultipliedFirst.rawValue)
        else { throw Failure.context }
        context.setFillColor(UIColor(red: 0.04, green: 0.07, blue: 0.12, alpha: 1).cgColor)
        context.fill(CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height)))
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        func draw(_ text: String, y: CGFloat, size: CGFloat, color: UIColor) {
            (text as NSString).draw(in: CGRect(x: 24, y: y, width: 912, height: 110),
                                   withAttributes: [.font: UIFont.systemFont(ofSize: size),
                                                    .foregroundColor: color,
                                                    .paragraphStyle: style])
        }
        let bodyStyle = NSMutableParagraphStyle()
        bodyStyle.alignment = .left
        bodyStyle.lineBreakMode = .byWordWrapping
        bodyStyle.paragraphSpacing = 12
        // Retain actual line/paragraph breaks. Long output is paginated in PiP.
        let characters = Array(text)
        let pageSize = 180
        let pageCount = max(1, (characters.count + pageSize - 1) / pageSize)
        let page = (tick / 25) % pageCount
        let first = min(characters.count, page * pageSize)
        let last = min(characters.count, first + pageSize)
        let visible = String(characters[first..<last])
        (visible as NSString).draw(in: CGRect(x: 36, y: 60, width: 888, height: 370),
            withAttributes: [.font: UIFont.systemFont(ofSize: 34), .foregroundColor: UIColor.white,
                             .paragraphStyle: bodyStyle])
        draw("BETA OCR · \(page + 1)/\(pageCount) · \(tick)", y: 455, size: 24, color: .systemTeal)
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault,
                imageBuffer: buffer, formatDescriptionOut: &format) == noErr,
              let format else { throw Failure.format }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 5),
                                       presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault,
                imageBuffer: buffer, formatDescription: format, sampleTiming: &timing,
                sampleBufferOut: &sample) == noErr, let sample else { throw Failure.sampleBuffer }
        return sample
    }
}
