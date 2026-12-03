import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import AutopostCore

/// A smooth diagonal gradient, which is what shows JPEG banding and blocking the most.
private func gradient(width: Int, height: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    let colors = [CGColor(srgbRed: 0.05, green: 0.08, blue: 0.2, alpha: 1), CGColor(srgbRed: 0.9, green: 0.6, blue: 0.3, alpha: 1)] as CFArray
    let ramp = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 1])!
    context.drawLinearGradient(ramp, start: .zero, end: CGPoint(x: width, y: height), options: [])
    return context.makeImage()!
}

private func pixels(_ image: CGImage) -> [UInt8] {
    var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
    let context = CGContext(
        data: &data, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return data
}

/// The average difference between two same-sized images, 0 for identical ones.
private func meanDifference(_ a: CGImage, _ b: CGImage) -> Double {
    let (x, y) = (pixels(a), pixels(b))
    var total = 0.0
    for index in 0..<x.count where index % 4 != 3 { total += abs(Double(x[index]) - Double(y[index])) }
    return total / Double(x.count / 4 * 3)
}

@Test func heavierCompressionMakesASmallerFileThatDiffersMore() throws {
    let source = gradient(width: 1080, height: 1350)

    let light = try #require(InstagramCompression.data(from: source, level: .light))
    let heavy = try #require(InstagramCompression.data(from: source, level: .heavy))
    let lightImage = try #require(InstagramCompression.image(from: source, level: .light))
    let heavyImage = try #require(InstagramCompression.image(from: source, level: .heavy))

    #expect(heavy.count < light.count)
    #expect(meanDifference(source, heavyImage) > meanDifference(source, lightImage))
    #expect(light.prefix(2) == Data([0xFF, 0xD8]))
}

@Test func photosWiderThan1080AreScaledDownToThatWidthKeepingTheirShape() throws {
    let source = gradient(width: 2160, height: 2700)

    let image = try #require(InstagramCompression.image(from: source, level: .light))

    #expect(image.width == 1080)
    #expect(image.height == 1350)
}

@Test func narrowerPhotosAreNeverEnlarged() throws {
    let image = try #require(InstagramCompression.image(from: gradient(width: 600, height: 750), level: .light))

    #expect(image.width == 600 && image.height == 750)
}

@Test func offLevelHasNoQualityAndSendsTheFileUntouched() throws {
    #expect(CompressionLevel.off.quality == nil)
    #expect(CompressionLevel.light.quality != nil)
    #expect(CompressionLevel.allCases.map(\.label) == ["None", "Light", "Heavy"])

    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
    defer { try? FileManager.default.removeItem(at: url) }
    try PostExporter.writeJPEG(gradient(width: 300, height: 200), to: url, quality: 0.9, metadata: [:])

    #expect(InstagramCompression.data(forFileAt: url, level: .off) == (try Data(contentsOf: url)))
    let heavy = try #require(InstagramCompression.data(forFileAt: url, level: .heavy))
    #expect(heavy != (try Data(contentsOf: url)))
}

@Test func levelParsesFromTheNamesTheWebPageSends() {
    #expect(CompressionLevel(name: "light") == .light)
    #expect(CompressionLevel(name: "heavy") == .heavy)
    #expect(CompressionLevel(name: "off") == .off)
    #expect(CompressionLevel(name: "nonsense") == .off)
    #expect(CompressionLevel(name: nil) == .off)
}
