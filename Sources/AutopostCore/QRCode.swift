import CoreGraphics
import CoreImage
import Foundation

public enum QRCode {
    /// A black-on-white QR code for `text`, each square drawn `pixelsPerModule` pixels wide, with a quiet border.
    public static func image(for text: String, pixelsPerModule: Int = 8) -> CGImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }

        let context = CIContext(options: [.useSoftwareRenderer: true])
        guard let small = context.createCGImage(output, from: output.extent) else { return nil }
        let quiet = 4
        let modules = small.width
        let side = (modules + 2 * quiet) * pixelsPerModule
        guard let bitmap = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        bitmap.setFillColor(gray: 1, alpha: 1)
        bitmap.fill(CGRect(x: 0, y: 0, width: side, height: side))
        // Nearest neighbour, so the squares stay sharp.
        bitmap.interpolationQuality = .none
        bitmap.draw(small, in: CGRect(x: quiet * pixelsPerModule, y: quiet * pixelsPerModule, width: modules * pixelsPerModule, height: modules * pixelsPerModule))
        return bitmap.makeImage()
    }
}
