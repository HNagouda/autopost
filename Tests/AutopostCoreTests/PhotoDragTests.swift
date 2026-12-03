import Foundation
import Testing

@testable import AutopostCore

@Test func aDraggedSlideIsFoundAgainByItsOwnIdentity() {
    let id = UUID()

    #expect(PhotoDrag.photoID(from: PhotoDrag.payload(for: id)) == id)
}

@Test func twoSlidesOfTheSameFileAreDraggedSeparately() {
    let url = URL(fileURLWithPath: "/a.jpg")
    let photo = Photo(url: url)
    let infoSlide = photo.duplicatedAsSingleSlide()

    #expect(photo.url == infoSlide.url)
    #expect(PhotoDrag.payload(for: photo.id) != PhotoDrag.payload(for: infoSlide.id))
}

@Test func textThatIsNotASlideIsRefused() {
    #expect(PhotoDrag.photoID(from: "hello") == nil)
    #expect(PhotoDrag.photoID(from: "autopost-photo:not-a-uuid") == nil)
    #expect(PhotoDrag.photoID(from: "") == nil)
    #expect(PhotoDrag.photoID(from: "file:///a.jpg") == nil)
}
