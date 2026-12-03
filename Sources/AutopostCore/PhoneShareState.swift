import CryptoKit
import Foundation

/// What the phone's web page needs to draw the feed and the profile: which posts there are, in which order, and how
/// many slides and what shape each one has. The pictures themselves are fetched slide by slide.
public struct PhoneShareState: Codable, Equatable, Sendable {
    public struct PostInfo: Codable, Equatable, Sendable {
        public var name: String
        public var slides: Int
        // Width over height of the slides in the feed, held to what Instagram shows.
        public var ratio: Double
    }

    public var handle: String
    // Changes when anything about how the posts look changes, so the page knows to load the slides again.
    public var version: String
    // Every post with at least one photo, in the library's order.
    public var posts: [PostInfo]
    // Indexes into `posts`: the selected post first, then the rest, as a follower scrolls into it.
    public var feed: [Int]
    // Indexes into `posts`, newest first, so the last post in the sidebar lands top left.
    public var profile: [Int]

    /// The posts the state talks about, in the order of `posts`.
    public static func visiblePosts(_ library: Library) -> [Post] {
        library.posts.filter { !$0.photos.isEmpty }
    }

    public static func make(library: Library, selectedPostID: Post.ID?, handle: String) -> PhoneShareState {
        let visible = visiblePosts(library)
        let infos = visible.map { post in
            PostInfo(name: post.name, slides: post.slides.count, ratio: feedRatio(of: post))
        }
        let selected = visible.firstIndex { $0.id == selectedPostID }
        var feed = Array(visible.indices)
        if let selected { feed.remove(at: selected); feed.insert(selected, at: 0) }

        let fingerprints = visible.map { PostFingerprint.make($0, export: library.export, cameraNames: library.cameraNames) }
        let version = SHA256.hash(data: Data(fingerprints.joined(separator: ",").utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
        return PhoneShareState(handle: handle, version: version, posts: infos, feed: feed, profile: Array(visible.indices.reversed()))
    }

    /// The shape of every slide of the post in the feed: that of its first slide, within Instagram's limits.
    private static func feedRatio(of post: Post) -> Double {
        let first = post.photos[0]
        let frame = post.frame(for: first)
        let ratio: Double
        if let fixed = frame.ratioValue {
            ratio = fixed
        } else if let source = try? ImageSource(url: first.url) {
            ratio = FrameLayout(photo: first, imageSizes: [first.crop.size(of: source.pixelSize)], frame: frame, canvasWidth: 1).slideRatio
        } else {
            ratio = InstagramFeed.tallestRatio
        }
        return min(max(ratio, InstagramFeed.tallestRatio), InstagramFeed.widestRatio)
    }
}
