import Foundation
import Testing

@testable import AutopostCore

@Test func fitShowsTheWholeCanvasEvenWhenItIsManySlidesWide() {
    // A long canvas: fitting the window gives 900, filling the height would give 3000.
    #expect(CanvasZoom.fit.width(fitting: 900, fullHeight: 3000) == 900)
}

@Test func fullHeightIsAtLeastAsWideAsFit() {
    #expect(CanvasZoom.fullHeight.width(fitting: 900, fullHeight: 3000) == 3000)
    // One photo: filling the height cannot be wider than the fit.
    #expect(CanvasZoom.fullHeight.width(fitting: 900, fullHeight: 600) == 900)
}

@Test func percentagesEnlargeTheFittedWidth() {
    #expect(CanvasZoom.percent200.width(fitting: 800, fullHeight: 0) == 1600)
    #expect(CanvasZoom.percent150.width(fitting: 0, fullHeight: 0) == 1)
}

@Test func fitNeverScrollsButEnlargingDoes() {
    let window = (width: 1000.0, height: 700.0)
    let fitted = (width: 920.0, height: 600.0)
    #expect(!CanvasZoom.fit.needsScrolling(canvas: fitted, in: window, padding: 40))
    let enlarged = (width: fitted.width * 1.5, height: fitted.height * 1.5)
    #expect(CanvasZoom.percent150.needsScrolling(canvas: enlarged, in: window, padding: 40))
}

@Test func labelsReadAsPercentagesExceptFitAndFullHeight() {
    #expect(CanvasZoom.allCases.map(\.label) == ["Fit to Screen", "Full Height", "150%", "200%", "300%", "400%"])
}
