import Foundation

/// How large the editor draws the canvas: the whole sequence shrunk to the window, or enlarged beyond it.
public enum CanvasZoom: String, CaseIterable, Sendable {
    case fit
    case fullHeight
    case percent150
    case percent200
    case percent300
    case percent400

    /// What the picker shows.
    public var label: String {
        switch self {
        case .fit: "Fit to Screen"
        case .fullHeight: "Full Height"
        case .percent150: "150%"
        case .percent200: "200%"
        case .percent300: "300%"
        case .percent400: "400%"
        }
    }

    /// The canvas width at this zoom. `fitWidth` is the width at which the whole canvas fits the window;
    /// `fullHeightWidth` is the width at which it is as tall as the window allows, which for a canvas of many
    /// slides is wider than the window.
    public func width(fitting fitWidth: Double, fullHeight fullHeightWidth: Double) -> Double {
        switch self {
        case .fit: max(fitWidth, 1)
        case .fullHeight: max(fullHeightWidth, fitWidth, 1)
        case .percent150: max(fitWidth * 1.5, 1)
        case .percent200: max(fitWidth * 2, 1)
        case .percent300: max(fitWidth * 3, 1)
        case .percent400: max(fitWidth * 4, 1)
        }
    }

    /// True when the canvas, with `padding` on every side, no longer fits in the window and has to scroll.
    public func needsScrolling(canvas: (width: Double, height: Double), in window: (width: Double, height: Double), padding: Double) -> Bool {
        canvas.width + 2 * padding > window.width + 0.5 || canvas.height + 2 * padding > window.height + 0.5
    }
}
