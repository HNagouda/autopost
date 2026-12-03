import Foundation
import Testing

@testable import AutopostCore

private func box() -> TextBox { TextBox() }

@Test func copyOfAPhotoSplitAcrossSlidesIsOneSlideWithNewIdentity() {
    var photo = Photo(url: URL(fileURLWithPath: "/a.jpg"))
    photo.slideCount = 2
    photo.crop = CropRect(x: 0.1, y: 0, width: 0.8, height: 1)
    photo.textBoxes = [box()]

    let copy = photo.duplicatedAsSingleSlide()

    #expect(copy.id != photo.id)
    #expect(copy.url == photo.url)
    #expect(copy.slideCount == 1)
    #expect(copy.crop == photo.crop)
    #expect(copy.textBoxes.isEmpty)
    #expect(photo.slideCount == 2)
}

@Test func copyOfACanvasIsTheFirstPhotoAloneWithoutBoxes() {
    var canvas = Photo(url: URL(fileURLWithPath: "/a.jpg"))
    canvas.stacked = [Photo(url: URL(fileURLWithPath: "/b.jpg"))]
    canvas.boxes = [CanvasBox(x: 0, y: 0, width: 1, height: 1), CanvasBox(x: 1, y: 0, width: 1, height: 1)]
    canvas.slideCount = 2
    canvas.gridSpacing = 0.05

    let copy = canvas.duplicatedAsSingleSlide()

    #expect(copy.url == canvas.url)
    #expect(copy.stacked.isEmpty)
    #expect(copy.boxes.isEmpty)
    #expect(copy.gridSpacing == nil)
    #expect(copy.slideCount == 1)
    #expect(canvas.isCanvas)
}

@Test func copyOfAPlainPhotoKeepsItsTextWithNewIds() {
    var photo = Photo(url: URL(fileURLWithPath: "/a.jpg"))
    photo.textBoxes = [box()]

    let copy = photo.duplicatedAsSingleSlide()

    #expect(copy.textBoxes.count == 1)
    #expect(copy.textBoxes[0].id != photo.textBoxes[0].id)
}
