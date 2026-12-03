import CoreImage
import Foundation
import Testing

@testable import AutopostCore

@Test func aQRCodeReadsBackAsTheSameAddress() throws {
    let address = "http://192.168.1.20:52814/0123456789abcdef0123456789abcdef/"

    let image = try #require(QRCode.image(for: address, pixelsPerModule: 8))
    let detector = try #require(CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
    let found = detector.features(in: CIImage(cgImage: image)).compactMap { ($0 as? CIQRCodeFeature)?.messageString }

    #expect(found == [address])
    #expect(image.width == image.height)
    #expect(image.width >= 21 * 8)
}

@Test func theLocalAddressIsOnAPrivateNetworkOrMissing() {
    let address = LocalNetwork.ipv4Address()

    #expect(address == nil || PrivateNetwork.isPrivate(address!))
}

@Test func theShareAddressHasTheCodeAndTheTrailingSlash() {
    #expect(LocalNetwork.shareURL(host: "192.168.1.20", port: 5000, token: "abc") == "http://192.168.1.20:5000/abc/")
}

@Test func askingAboutOpenWiFiNeverCrashes() {
    _ = LocalNetwork.isOpenWiFi()
}
