import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// How hard the simulated Instagram upload squeezes a photo. Instagram does not publish the quality it uses, so
/// these two levels are stand-ins that show how a photo can degrade, not what it will look like exactly.
public enum CompressionLevel: String, CaseIterable, Sendable, Identifiable {
    case off, light, heavy

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .off: "None"
        case .light: "Light"
        case .heavy: "Heavy"
        }
    }

    /// JPEG quality of the second pass; nil leaves the photo as exported.
    public var quality: Double? {
        switch self {
        case .off: nil
        case .light: 0.80
        case .heavy: 0.55
        }
    }

    /// From a name in a request; anything unknown means no compression.
    public init(name: String?) {
        self = name.flatMap(Self.init(rawValue:)) ?? .off
    }
}

/// A second JPEG pass like the one an upload goes through: scaled down to 1080 px wide when it is wider, then
/// compressed again in sRGB.
public enum InstagramCompression {
    public static let maxWidth = 1080

    /// The compressed JPEG bytes, or nil if the image cannot be processed. `.off` returns a plain high-quality JPEG.
    public static func data(from image: CGImage, level: CompressionLevel) -> Data? {
        guard let scaled = scaledToFeedWidth(image) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, scaled, [kCGImageDestinationLossyCompressionQuality: level.quality ?? 0.92] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }

    /// The photo as it would look after compression.
    public static func image(from image: CGImage, level: CompressionLevel) -> CGImage? {
        data(from: image, level: level).flatMap(decode)
    }

    /// For a file already on disk: `.off` sends it untouched, anything else decodes and compresses it.
    public static func data(forFileAt url: URL, level: CompressionLevel) -> Data? {
        if level == .off { return try? Data(contentsOf: url) }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return data(from: image, level: level)
    }

    /// Decodes JPEG bytes into an image.
    public static func decode(_ data: Data) -> CGImage? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
    }

    private static func scaledToFeedWidth(_ image: CGImage) -> CGImage? {
        let width = min(image.width, maxWidth)
        let height = max(Int((Double(image.height) * Double(width) / Double(image.width)).rounded()), 1)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}
