import AppKit
import CoreGraphics
import CoreText
import Foundation

/// Draws the info slide's backdrop and table over a photo, with no window needed. The exporter and the preview
/// both call `overlay`, so what is seen is what is written.
public enum InfoCardRenderer {
    // Laid out on a 1000-unit wide slide and scaled, as text boxes are, so it looks the same at any size.
    private static let referenceWidth = 1000.0
    private static let marginLeft = 100.0
    private static let headlineFont = 40.0
    private static let detailFont = 30.0
    private static let headlineStep = 78.0
    private static let detailStep = 66.0
    private static let iconSize = 34.0
    private static let textOffset = 80.0
    private static let dividerWidth = 400.0
    private static let dividerGap = 34.0
    // How far across the slide the blurred, darkened part stays solid, and where it has faded out.
    private static let solidUntil = 0.30
    private static let clearFrom = 0.75
    private static let darkening = 0.5
    private static let blurFraction = 0.045

    /// A transparent image of `size`: the left of the photo blurred and darkened, fading out to the right, with the
    /// table on top. `photo` covers the whole slide, centred, as the exporter draws a photo with no border.
    public static func overlay(photo: CGImage, card: InfoCard, size: CGSize) -> CGImage? {
        let width = Int(size.width.rounded()), height = Int(size.height.rounded())
        guard width > 0, height > 0, let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let canvas = CGRect(x: 0, y: 0, width: width, height: height)

        context.beginTransparencyLayer(auxiliaryInfo: nil)
        if let blurred = FrameRenderer.blurredFill(photo, canvas: canvas, sigmaFraction: blurFraction) {
            context.draw(blurred, in: canvas)
        }
        context.setFillColor(color(card.style.backdropColor, alpha: darkening))
        context.fill(canvas)
        // Keeps the backdrop only where this gradient is opaque.
        context.setBlendMode(.destinationIn)
        if let gradient = CGGradient(
            colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray,
            locations: [0, solidUntil, clearFrom]
        ) {
            context.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: canvas.width, y: 0), options: [.drawsAfterEndLocation])
        }
        context.endTransparencyLayer()

        drawTable(card, in: context, size: canvas.size)
        return context.makeImage()
    }

    private static func drawTable(_ card: InfoCard, in context: CGContext, size: CGSize) {
        guard !card.isEmpty else { return }
        let scale = size.width / referenceWidth
        let referenceHeight = size.height / scale
        let hasDivider = !card.headline.isEmpty && !card.details.isEmpty
        let total = Double(card.headline.count) * headlineStep + (hasDivider ? dividerGap * 2 : 0) + Double(card.details.count) * detailStep
        var y = (referenceHeight - total) / 2

        context.saveGState()
        context.scaleBy(x: scale, y: scale)
        context.textMatrix = .identity
        for row in card.headline {
            draw(row, style: card.style, fontSize: headlineFont, centerY: y + headlineStep / 2, in: context, referenceHeight: referenceHeight)
            y += headlineStep
        }
        if hasDivider {
            y += dividerGap
            context.setStrokeColor(color(card.style.textColor, alpha: 0.35))
            context.setLineWidth(1.5)
            context.move(to: CGPoint(x: marginLeft, y: referenceHeight - y))
            context.addLine(to: CGPoint(x: marginLeft + dividerWidth, y: referenceHeight - y))
            context.strokePath()
            y += dividerGap
        }
        for row in card.details {
            draw(row, style: card.style, fontSize: detailFont, centerY: y + detailStep / 2, in: context, referenceHeight: referenceHeight)
            y += detailStep
        }
        context.restoreGState()
    }

    /// `centerY` is measured from the top, in reference units; the context's origin is bottom left.
    private static func draw(_ row: InfoRow, style: InfoStyle, fontSize: Double, centerY: Double, in context: CGContext, referenceHeight: Double) {
        let font = font(style.fontFamily, size: fontSize)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color(style.textColor, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: row.text, attributes: attributes))
        let capHeight = CTFontGetCapHeight(font)
        let baseline = referenceHeight - centerY - capHeight / 2
        context.textPosition = CGPoint(x: marginLeft + textOffset, y: baseline)
        CTLineDraw(line, context)

        if let icon = symbol(row.symbol, color: style.iconColor, pointSize: iconSize * (fontSize / headlineFont) + 6) {
            let iconHeight = Double(icon.height) / 2
            let iconWidth = Double(icon.width) / 2
            let box = CGRect(x: marginLeft + (iconSize - iconWidth) / 2, y: referenceHeight - centerY - iconHeight / 2, width: iconWidth, height: iconHeight)
            context.draw(icon, in: box)
        }
    }

    private static func color(_ color: FrameColor, alpha: Double) -> CGColor {
        CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: alpha)
    }

    private static func font(_ family: String, size: Double) -> CTFont {
        if family == TextBox.systemFontFamily { return CTFontCreateUIFontForLanguage(.system, size, nil) ?? CTFontCreateWithName("Helvetica" as CFString, size, nil) }
        return CTFontCreateWithName(family as CFString, size, nil)
    }

    /// An SF Symbol drawn in `tint` at twice `pointSize`, so it stays sharp when the slide is larger than the reference.
    private static func symbol(_ name: String, color tint: FrameColor, pointSize: Double) -> CGImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize * 2, weight: .regular)
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration) else { return nil }
        let size = image.size
        guard size.width > 0, size.height > 0, let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width.rounded(.up)), pixelsHigh: Int(size.height.rounded(.up)), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        let rect = CGRect(origin: .zero, size: CGSize(width: bitmap.pixelsWide, height: bitmap.pixelsHigh))
        image.draw(in: rect)
        NSColor(srgbRed: tint.red, green: tint.green, blue: tint.blue, alpha: 1).set()
        rect.fill(using: .sourceIn)
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.cgImage
    }
}
