import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import AutopostCore

private func info(width: Double = 9328, height: Double = 6219, lens: String? = "E 28-75mm F2.8 A063", takenAt: String? = "2026:10:19 17:58:33") -> PhotoInfo {
    var exif: [CFString: Any] = [:]
    if let lens { exif[kCGImagePropertyExifLensModel] = lens }
    if let takenAt { exif[kCGImagePropertyExifDateTimeOriginal] = takenAt }
    return PhotoInfo(properties: [kCGImagePropertyExifDictionary: exif], pixelSize: CGSize(width: width, height: height), fileSize: nil)
}

private func matches(_ text: String?, _ pattern: String) -> Bool {
    guard let text, let regex = try? Regex(pattern) else { return false }
    return text.wholeMatch(of: regex) != nil
}

private let fullSettings = CameraSettings(camera: "Sony A7R VI", focalLength: "32mm", aperture: "ƒ/6.3", shutter: "1/8s", iso: "ISO 100")

@Test func cardListsTheShotSettingsFirstAndTheGearAndFileAfter() {
    let card = InfoCard.make(settings: fullSettings, info: info())

    #expect(card.headline.map(\.text) == ["ƒ/6.3", "1/8s", "ISO 100", "32mm"])
    #expect(card.details.map(\.text).prefix(3) == ["Sony A7R VI", "E 28-75mm F2.8 A063", "19.10.2026"])
    // 9328 × 6219 is 58.0 megapixels, written with the Mac's own decimal separator.
    #expect(matches(card.details.last?.text, #"9328 × 6219 px \(58[.,]0 MP\)"#))
}

@Test func sizeRowGivesThePixelsAndTheEquivalentMegapixels() {
    func size(_ width: Double, _ height: Double) -> String? {
        InfoCard.make(settings: CameraSettings(), info: info(width: width, height: height, lens: nil, takenAt: nil)).details.first?.text
    }

    #expect(matches(size(6431, 4289), #"6431 × 4289 px \(27[.,]6 MP\)"#))
    #expect(matches(size(4000, 3000), #"4000 × 3000 px \(12[.,]0 MP\)"#))
    #expect(matches(size(1080, 1350), #"1080 × 1350 px \(1[.,]5 MP\)"#))
}

@Test func cardNeverShowsPlaceOrLocation() {
    var withPlace = info()
    withPlace.place = "Bled, Slovenia"
    withPlace.latitude = 46.3
    withPlace.longitude = 14.1

    let card = InfoCard.make(settings: fullSettings, info: withPlace)

    #expect(!(card.headline + card.details).contains { $0.text.contains("Bled") || $0.symbol.contains("mappin") })
}

@Test func rowsWithoutDataAreLeftOut() {
    let card = InfoCard.make(settings: CameraSettings(aperture: "ƒ/2"), info: info(lens: nil, takenAt: nil))

    #expect(card.headline.map(\.text) == ["ƒ/2"])
    #expect(card.details.count == 1)
    #expect(card.details[0].text.hasPrefix("9328 × 6219 px"))
    #expect(InfoCard.make(settings: CameraSettings(), info: nil).isEmpty)
}

@Test func infoSlideIsACopyOnOneSlideWithNoBorderAndNoText() {
    var photo = Photo(url: URL(fileURLWithPath: "/a.jpg"))
    photo.textBoxes = [TextBox()]
    photo.slideCount = 2
    photo.crop = CropRect(x: 0.1, y: 0, width: 0.8, height: 1)

    let slide = photo.makingInfoSlide()

    #expect(slide.isInfoSlide)
    #expect(!photo.isInfoSlide)
    #expect(slide.id != photo.id)
    #expect(slide.url == photo.url)
    #expect(slide.slideCount == 1)
    #expect(slide.textBoxes.isEmpty)
    #expect(slide.adjustments.borderPercent == 0)
    #expect(slide.crop == photo.crop)
}

@Test func infoSlideSurvivesSavingAndAnOldLibraryStillLoads() throws {
    let slide = Photo(url: URL(fileURLWithPath: "/a.jpg")).makingInfoSlide()
    let data = try JSONEncoder().encode(slide)
    #expect(try JSONDecoder().decode(Photo.self, from: data).isInfoSlide)

    let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","url":"file:///a.jpg"}"#
    #expect(try !JSONDecoder().decode(Photo.self, from: Data(old.utf8)).isInfoSlide)
    #expect(slide.duplicated().isInfoSlide)
}

@Test func overlayIsDarkAndOpaqueOnTheLeftAndClearOnTheRight() throws {
    let context = CGContext(
        data: nil, width: 400, height: 500, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    context.setFillColor(CGColor(srgbRed: 0.9, green: 0.8, blue: 0.2, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 400, height: 500))
    let photo = try #require(context.makeImage())

    let overlay = try #require(InfoCardRenderer.overlay(photo: photo, card: InfoCard.make(settings: fullSettings, info: info()), size: CGSize(width: 400, height: 500)))

    #expect(overlay.width == 400 && overlay.height == 500)
    let alpha = try #require(alphaProfile(overlay))
    #expect(alpha.left > 0.9)
    #expect(alpha.right < 0.05)
}

/// The average alpha of the leftmost and the rightmost tenth of an image.
private func alphaProfile(_ image: CGImage) -> (left: Double, right: Double)? {
    let width = image.width, height = image.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    guard let context = CGContext(
        data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    func mean(_ range: Range<Int>) -> Double {
        var total = 0.0, count = 0.0
        for y in 0..<height { for x in range { total += Double(pixels[(y * width + x) * 4 + 3]); count += 1 } }
        return total / count / 255
    }
    return (mean(0..<(width / 10)), mean((width - width / 10)..<width))
}

@Test func infoSlidePhotoFillsTheWholeSlideWhateverItsShape() {
    var frame = FrameSettings()
    frame.ratio = .portrait4x5
    let landscape = CGSize(width: 3000, height: 2000)
    let slide = Photo(url: URL(fileURLWithPath: "/a.jpg")).makingInfoSlide()

    let layout = FrameLayout(photo: slide, imageSizes: [landscape], frame: frame, canvasWidth: 1080)
    let plain = FrameLayout(photo: Photo(url: URL(fileURLWithPath: "/a.jpg")), imageSizes: [landscape], frame: frame, canvasWidth: 1080)

    #expect(layout.canvasSize == CGSize(width: 1080, height: 1350))
    #expect(layout.imageRects == [CGRect(x: 0, y: 0, width: 1080, height: 1350)])
    #expect(layout.captionRect == nil)
    #expect(plain.imageRects != layout.imageRects)
}

@Test func everyFieldIsShownUnlessTheUserHidesIt() {
    let all = InfoCard.make(settings: fullSettings, info: info())
    #expect((all.headline + all.details).count == InfoField.allCases.count)

    let card = InfoCard.make(settings: fullSettings, info: info(), hidden: [.iso, .lens, .size])

    #expect(card.headline.map(\.text) == ["ƒ/6.3", "1/8s", "32mm"])
    #expect(card.details.map(\.text) == ["Sony A7R VI", "19.10.2026"])
}

@Test func hidingEverythingInARowGroupRemovesTheGroup() {
    let card = InfoCard.make(settings: fullSettings, info: info(), hidden: [.aperture, .shutter, .iso, .focalLength])

    #expect(card.headline.isEmpty)
    #expect(card.details.count == 4)
}

@Test func hiddenFieldsAreKeptWithThePhotoAndItsCopies() throws {
    var slide = Photo(url: URL(fileURLWithPath: "/a.jpg")).makingInfoSlide()
    #expect(slide.infoHidden.isEmpty)
    slide.infoHidden = [.date, .size]

    let reloaded = try JSONDecoder().decode(Photo.self, from: JSONEncoder().encode(slide))

    #expect(reloaded.infoHidden == [.date, .size])
    #expect(slide.duplicated().infoHidden == [.date, .size])
}

@Test func everyFieldHasALabelAndASymbol() {
    #expect(InfoField.allCases.allSatisfy { !$0.label.isEmpty && !$0.symbol.isEmpty })
    #expect(Set(InfoField.allCases.map(\.symbol)).count == InfoField.allCases.count)
}

// MARK: style

@Test func infoStyleStartsAsSystemFontWhiteTextAndABlackBackdrop() {
    let style = InfoStyle()

    #expect(style.fontFamily == TextBox.systemFontFamily)
    #expect(style.textColor == .white)
    #expect(style.iconColor == .white)
    #expect(style.backdropColor == FrameColor(red: 0, green: 0, blue: 0))
}

@Test func infoStyleIsKeptWithThePhotoItsCopiesAndOldLibraries() throws {
    var slide = Photo(url: URL(fileURLWithPath: "/a.jpg")).makingInfoSlide()
    slide.infoStyle.fontFamily = "Futura"
    slide.infoStyle.textColor = FrameColor(red: 1, green: 0.8, blue: 0.2)

    let reloaded = try JSONDecoder().decode(Photo.self, from: JSONEncoder().encode(slide))
    #expect(reloaded.infoStyle == slide.infoStyle)
    #expect(slide.duplicated().infoStyle == slide.infoStyle)

    let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","url":"file:///a.jpg","infoSlide":true}"#
    #expect(try JSONDecoder().decode(Photo.self, from: Data(old.utf8)).infoStyle == InfoStyle())
}

@Test func theCardCarriesTheStyleToTheRenderer() {
    var style = InfoStyle()
    style.fontFamily = "Georgia"

    #expect(InfoCard.make(settings: fullSettings, info: info(), style: style).style == style)
    #expect(InfoCard.make(settings: fullSettings, info: info()).style == InfoStyle())
}

/// The share of the overlay's opaque pixels that are close to `target`, which tells which colour was drawn.
private func share(of image: CGImage, near target: (r: Int, g: Int, b: Int), tolerance: Int = 60) -> Double {
    let width = image.width, height = image.height
    var data = [UInt8](repeating: 0, count: width * height * 4)
    guard let context = CGContext(
        data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return 0 }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    var opaque = 0, near = 0
    for index in stride(from: 0, to: data.count, by: 4) where data[index + 3] > 250 {
        opaque += 1
        let (r, g, b) = (Int(data[index]), Int(data[index + 1]), Int(data[index + 2]))
        if abs(r - target.r) < tolerance, abs(g - target.g) < tolerance, abs(b - target.b) < tolerance { near += 1 }
    }
    return opaque == 0 ? 0 : Double(near) / Double(opaque)
}

private func overlay(style: InfoStyle) throws -> CGImage {
    let context = CGContext(
        data: nil, width: 540, height: 675, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    context.setFillColor(CGColor(srgbRed: 0.25, green: 0.3, blue: 0.4, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 540, height: 675))
    let photo = try #require(context.makeImage())
    let card = InfoCard.make(settings: fullSettings, info: info(), style: style)
    return try #require(InfoCardRenderer.overlay(photo: photo, card: card, size: CGSize(width: 540, height: 675)))
}

@Test func textIsDrawnInTheChosenColour() throws {
    var red = InfoStyle()
    red.textColor = FrameColor(red: 1, green: 0, blue: 0)
    red.iconColor = FrameColor(red: 1, green: 0, blue: 0)

    #expect(try share(of: overlay(style: red), near: (255, 0, 0)) > 0.002)
    #expect(try share(of: overlay(style: InfoStyle()), near: (255, 0, 0)) < 0.0005)
    #expect(try share(of: overlay(style: InfoStyle()), near: (255, 255, 255)) > 0.002)
}

@Test func theBackdropTakesTheChosenColour() throws {
    var light = InfoStyle()
    light.backdropColor = FrameColor(red: 1, green: 1, blue: 1)
    light.textColor = FrameColor(red: 0, green: 0, blue: 0)
    light.iconColor = FrameColor(red: 0, green: 0, blue: 0)

    #expect(try share(of: overlay(style: light), near: (255, 255, 255), tolerance: 140) > 0.3)
    #expect(try share(of: overlay(style: InfoStyle()), near: (255, 255, 255), tolerance: 140) < 0.12)
}
