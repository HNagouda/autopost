import Foundation

/// What is carried when a slide is dragged inside the app. It names the slide, not its file, because a photo and the
/// info slide or copy made from it share one file and must still be moved one at a time.
public enum PhotoDrag {
    private static let prefix = "autopost-photo:"

    public static func payload(for id: Photo.ID) -> String {
        prefix + id.uuidString
    }

    /// The slide a payload names, or nil for any other text.
    public static func photoID(from text: String) -> Photo.ID? {
        guard text.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(text.dropFirst(prefix.count)))
    }
}
