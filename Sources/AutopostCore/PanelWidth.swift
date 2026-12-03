import Foundation

/// The width of the phone panel, which the user drags to make the phone larger or smaller.
public enum PanelWidth {
    public static let standard = 320.0
    public static let minimum = 320.0
    public static let maximum = 900.0

    /// `width` kept between the smallest and largest panel; a damaged saved value falls back to the standard.
    public static func clamped(_ width: Double) -> Double {
        guard width.isFinite else { return standard }
        return min(max(width, minimum), maximum)
    }

    /// The width after dragging the panel's left edge by `translation`: dragging left makes the panel wider.
    public static func dragged(from start: Double, by translation: Double) -> Double {
        clamped(start - translation)
    }
}
