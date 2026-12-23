import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import AutopostCore

/// A 300 x 200 JPEG with a GPS position, a written city and a camera serial number.
private func writeSourcePhoto(to url: URL) throws {
    let context = CGContext(
        data: nil, width: 300, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    context.setFillColor(CGColor(srgbRed: 0.8, green: 0.3, blue: 0.2, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 300, height: 200))

    let metadata: [CFString: Any] = [
        kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 52.1, kCGImagePropertyGPSLatitudeRef: "N"],
        kCGImagePropertyIPTCDictionary: [kCGImagePropertyIPTCCity: "Zeist", kCGImagePropertyIPTCCopyrightNotice: "Harsh"],
        kCGImagePropertyExifDictionary: [kCGImagePropertyExifBodySerialNumber: "1234567", kCGImagePropertyExifFNumber: 2.8],
    ]
    try PostExporter.writeJPEG(context.makeImage()!, to: url, quality: 0.9, metadata: metadata)
}

private func properties(of url: URL) -> [CFString: Any] {
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
}

@Test func croppedExportHasTheCropShapeAndNoLocationOrSerialNumber() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let sourceURL = folder.appendingPathComponent("source.jpg")
    try writeSourcePhoto(to: sourceURL)

    var photo = Photo(url: sourceURL)
    photo.crop = CropRect.full.fitted(toShape: 1, imageAspect: 1.5)
    var frame = FrameSettings()
    frame.ratio = .original
    frame.borderPercent = 0
    let target = folder.appendingPathComponent("out.jpg")
    try PostExporter.exportPhoto(photo, to: [target], frame: frame, settings: ExportSettings(), cameraNames: [:])

    let exported = properties(of: target)
    let iptc = exported[kCGImagePropertyIPTCDictionary] as? [CFString: Any] ?? [:]
    let exif = exported[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
    // A square crop with no border at the 1080 px Instagram width.
    #expect(exported[kCGImagePropertyPixelWidth] as? Int == 1080)
    #expect(exported[kCGImagePropertyPixelHeight] as? Int == 1080)
    #expect(exported[kCGImagePropertyGPSDictionary] == nil)
    #expect(iptc[kCGImagePropertyIPTCCity] == nil)
    #expect(iptc[kCGImagePropertyIPTCCopyrightNotice] as? String == "Harsh")
    #expect(exif[kCGImagePropertyExifBodySerialNumber] == nil)
    #expect(exif[kCGImagePropertyExifFNumber] as? Double == 2.8)
}

@Test func panoramaOverTwoSlidesWritesTwoSlidesInCarouselOrder() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let sourceURL = folder.appendingPathComponent("source.jpg")
    try writeSourcePhoto(to: sourceURL)

    var post = Post(name: "Alps", frame: FrameSettings())
    var panorama = Photo(url: sourceURL)
    panorama.slideCount = 2
    post.photos = [panorama, Photo(url: sourceURL)]
    var settings = ExportSettings()
    settings.destination = folder
    let files = try await PostExporter.export(post, settings: settings, cameraNames: [:]) { _ in }

    #expect(files.map(\.lastPathComponent) == ["alps-01.jpg", "alps-02.jpg", "alps-03.jpg"])
    for file in files {
        #expect(properties(of: file)[kCGImagePropertyPixelWidth] as? Int == 1080)
        #expect(properties(of: file)[kCGImagePropertyPixelHeight] as? Int == 1350)
    }
}

@Test func canvasOfThreePhotosExportsOneFilePerSlide() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let sourceURL = folder.appendingPathComponent("source.jpg")
    try writeSourcePhoto(to: sourceURL)

    var post = Post(name: "Alps", frame: FrameSettings())
    let photos = [Photo(url: sourceURL), Photo(url: sourceURL), Photo(url: sourceURL)]
    let canvas = try #require(Photo.canvas(of: photos, template: .overlaySplit, slideRatio: 0.8, seed: 7))
    post.photos = [canvas, Photo(url: sourceURL)]
    var settings = ExportSettings()
    settings.destination = folder
    let files = try await PostExporter.export(post, settings: settings, cameraNames: [:]) { _ in }

    #expect(files.count == canvas.slideCount + 1)
    for file in files {
        #expect(properties(of: file)[kCGImagePropertyPixelWidth] as? Int == 1080)
        #expect(properties(of: file)[kCGImagePropertyPixelHeight] as? Int == 1350)
    }
}

@Test(arguments: [2, 12, 50])
func stackExportsAsOneSlide(count: Int) async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let sourceURL = folder.appendingPathComponent("source.jpg")
    try writeSourcePhoto(to: sourceURL)

    var post = Post(name: "Alps", frame: FrameSettings())
    var stack = Photo(url: sourceURL)
    stack.stacked = (1..<count).map { _ in Photo(url: sourceURL) }
    post.photos = [stack]
    var settings = ExportSettings()
    settings.destination = folder
    let files = try await PostExporter.export(post, settings: settings, cameraNames: [:]) { _ in }

    #expect(files.map(\.lastPathComponent) == ["alps-01.jpg"])
    #expect(properties(of: files[0])[kCGImagePropertyPixelHeight] as? Int == 1350)
}

@Test(arguments: [("..", "Post"), (" ..", "Post"), (". ..", "Post"), (".hidden", "hidden"), ("Trip/1", "Trip-1"), ("  ", "Post")])
func exportFolderNameStaysInsideTheExportFolder(name: String, folder: String) {
    #expect(PostExporter.safeFileName(name) == folder)
}

@Test func canvasAtFullResolutionStaysUnderThePixelLimit() {
    // The first photo is 9000 px wide in a box a fifth of a slide wide: at native size a slide would be 45,000 px.
    var canvas = Photo(url: URL(fileURLWithPath: "/a.jpg"))
    canvas.stacked = [Photo(url: URL(fileURLWithPath: "/b.jpg"))]
    canvas.slideCount = 3
    canvas.boxes = [CanvasBox(x: 0, y: 0, width: 0.2, height: 0.2), CanvasBox(x: 1, y: 0, width: 1, height: 1)]
    var frame = FrameSettings()
    frame.ratio = .portrait4x5

    let sizes = [CGSize(width: 9000, height: 6000), CGSize(width: 6000, height: 4000)]
    let width = PostExporter.canvasWidth(for: canvas, croppedSizes: sizes, frame: frame, size: .fullResolution, hasCaption: false)

    #expect(width * 3 * width / 0.8 <= PostExporter.maxFreeCanvasPixels)
    #expect(width > 5000)
}

@Test func boxFromADamagedLibraryIsCutDownToASizeThatCanBeDrawn() {
    let box = CanvasBox(x: 0, y: 0, width: 1e16, height: 1e16).kept(onSlides: 2)

    #expect(box.width == CanvasBox.maximumWidth)
    #expect(box.height == CanvasBox.maximumHeight)
}


@Test func blankCanvasExportsWithoutImageFiles() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    var canvas = Photo.blankCanvas()
    canvas.setCanvasSlideCount(2)
    var post = Post(name: "Blank", frame: FrameSettings())
    post.photos = [canvas]
    var settings = ExportSettings()
    settings.destination = folder
    let files = try await PostExporter.export(post, settings: settings, cameraNames: [:]) { _ in }
    #expect(files.count == 2)
    for file in files {
        #expect(properties(of: file)[kCGImagePropertyPixelWidth] as? Int == 1080)
        #expect(properties(of: file)[kCGImagePropertyPixelHeight] as? Int == 1350)
    }
}

@Test func canvasRotationAndFlipAreRenderedAroundThePhotoCentre() throws {
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    let source = CGContext(data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0,
                           space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    source.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    source.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
    source.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    source.fill(CGRect(x: 20, y: 0, width: 20, height: 20))
    let image = try #require(source.makeImage())
    var frame = FrameSettings()
    frame.ratio = .square
    var box = CanvasBox(x: 0.3, y: 0.4, width: 0.4, height: 0.2)
    box.rotation = 90
    box.flipHorizontal = true
    let layout = FrameLayout(canvasBoxes: [box], slideCount: 1, frame: frame, canvasWidth: 100)
    let rendered = try #require(FrameRenderer.render(images: [image], layout: layout, frame: frame, caption: nil, textBoxes: [], isSharpening: false))

    func pixel(_ x: Int, _ y: Int) throws -> [UInt8] {
        let sample = try #require(rendered.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
        let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Array(UnsafeBufferPointer(start: context.data!.assumingMemoryBound(to: UInt8.self), count: 3))
    }

    let top = try pixel(50, 35)
    let bottom = try pixel(50, 65)
    let outside = try pixel(35, 50)
    #expect(top == [0, 0, 255])
    #expect(bottom == [255, 0, 0])
    #expect(outside == [255, 255, 255])
}
