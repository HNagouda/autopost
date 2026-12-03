import CryptoKit
import Foundation

/// A short code that changes whenever anything that changes how a post's slides look changes: its photos, frame,
/// text, the export quality and the camera names. The phone preview uses it to know when to render again.
public enum PostFingerprint {
    private struct Content: Encodable {
        var post: Post
        var size: ExportSize
        var quality: Double
        var isSharpening: Bool
        var cameraNames: [String: String]
    }

    public static func make(_ post: Post, export: ExportSettings, cameraNames: [String: String]) -> String {
        var post = post
        post.lastExportedAt = nil
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let content = Content(post: post, size: export.size, quality: export.quality, isSharpening: export.isSharpening, cameraNames: cameraNames)
        let data = (try? encoder.encode(content)) ?? Data()
        return SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    }
}
