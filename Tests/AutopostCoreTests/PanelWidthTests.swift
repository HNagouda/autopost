import Foundation
import Testing

@testable import AutopostCore

@Test func draggingTheLeftEdgeLeftWidensThePanel() {
    #expect(PanelWidth.dragged(from: 320, by: -100) == 420)
    #expect(PanelWidth.dragged(from: 400, by: 40) == 360)
}

@Test func panelStaysBetweenTheSmallestAndLargestWidth() {
    #expect(PanelWidth.dragged(from: 320, by: 500) == PanelWidth.minimum)
    #expect(PanelWidth.dragged(from: 320, by: -5000) == PanelWidth.maximum)
}

@Test func aDamagedSavedWidthFallsBackToStandard() {
    #expect(PanelWidth.clamped(.nan) == PanelWidth.standard)
    #expect(PanelWidth.clamped(.infinity) == PanelWidth.standard)
}
