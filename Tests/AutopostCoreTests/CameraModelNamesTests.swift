import Foundation
import Testing

@testable import AutopostCore

@Test func modelCodesBecomeTheNamesPhotographersUse() {
    #expect(CameraModelNames.name(for: "ILCE-7RM6") == "Sony A7R VI")
    #expect(CameraModelNames.name(for: "ILCE-7M5") == "Sony A7 V")
    #expect(CameraModelNames.name(for: "X-T5") == "Fujifilm X-T5")
    #expect(CameraModelNames.name(for: "GFX100S") == "Fujifilm GFX 100S")
    #expect(CameraModelNames.name(for: "GFX100S II") == "Fujifilm GFX 100S II")
    #expect(CameraModelNames.name(for: "X100VI") == "Fujifilm X100VI")
    #expect(CameraModelNames.name(for: "L2D-20c") == "DJI Mavic 3 Classic")
}

@Test func lookupIgnoresCaseAndSurroundingSpaces() {
    #expect(CameraModelNames.name(for: "  ilce-7rm6 ") == "Sony A7R VI")
}

@Test func unknownModelsHaveNoBuiltInName() {
    #expect(CameraModelNames.name(for: "FC3582") == nil)
    #expect(CameraModelNames.name(for: "") == nil)
}

@Test func theUsersOwnNameBeatsTheBuiltInOne() {
    let photo = Photo(url: URL(fileURLWithPath: "/a.jpg"))
    let exif = CameraSettings(camera: "ILCE-7RM6")

    #expect(photo.cameraSettings(exif: exif, cameraNames: [:]).camera == "Sony A7R VI")
    #expect(photo.cameraSettings(exif: exif, cameraNames: ["ILCE-7RM6": "Il mio corpo"]).camera == "Il mio corpo")
    #expect(photo.cameraSettings(exif: CameraSettings(camera: "Unknown 1"), cameraNames: [:]).camera == "Unknown 1")
}

@Test func aCameraTypedOverTheExifStillWins() {
    var photo = Photo(url: URL(fileURLWithPath: "/a.jpg"))
    photo.cameraOverrides = CameraSettings(camera: "Leica M6")

    #expect(photo.cameraSettings(exif: CameraSettings(camera: "ILCE-7RM6"), cameraNames: [:]).camera == "Leica M6")
}
