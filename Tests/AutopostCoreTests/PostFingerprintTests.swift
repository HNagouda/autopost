import Foundation
import Testing

@testable import AutopostCore

private func post() -> Post {
    var post = Post(name: "Trip", frame: FrameSettings())
    post.photos = [Photo(url: URL(fileURLWithPath: "/a.jpg")), Photo(url: URL(fileURLWithPath: "/b.jpg"))]
    return post
}

@Test func theSamePostGivesTheSameFingerprintEveryTime() {
    let one = post()
    var two = one
    two.lastExportedAt = Date()

    #expect(PostFingerprint.make(one, export: ExportSettings(), cameraNames: [:]) == PostFingerprint.make(one, export: ExportSettings(), cameraNames: [:]))
    // When it was last exported has no effect on how it looks.
    #expect(PostFingerprint.make(one, export: ExportSettings(), cameraNames: [:]) == PostFingerprint.make(two, export: ExportSettings(), cameraNames: [:]))
}

@Test func anythingThatChangesTheLookChangesTheFingerprint() {
    let base = post()
    let reference = PostFingerprint.make(base, export: ExportSettings(), cameraNames: [:])

    var moved = base; moved.photos.reverse()
    var border = base; border.frame.borderPercent += 1
    var texted = base; texted.photos[0].textBoxes = [TextBox()]
    var sharper = ExportSettings(); sharper.isSharpening.toggle()

    #expect(PostFingerprint.make(moved, export: ExportSettings(), cameraNames: [:]) != reference)
    #expect(PostFingerprint.make(border, export: ExportSettings(), cameraNames: [:]) != reference)
    #expect(PostFingerprint.make(texted, export: ExportSettings(), cameraNames: [:]) != reference)
    #expect(PostFingerprint.make(base, export: sharper, cameraNames: [:]) != reference)
    #expect(PostFingerprint.make(base, export: ExportSettings(), cameraNames: ["ILCE-7RM6": "Sony A7R VI"]) != reference)
}

@Test func whereTheExportGoesDoesNotChangeTheFingerprint() {
    var elsewhere = ExportSettings()
    elsewhere.destination = URL(fileURLWithPath: "/tmp/elsewhere")

    let base = post()
    #expect(PostFingerprint.make(base, export: elsewhere, cameraNames: [:]) == PostFingerprint.make(base, export: ExportSettings(), cameraNames: [:]))
}
