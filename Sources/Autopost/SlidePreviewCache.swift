import AppKit
import AutopostCore
import Foundation
import Observation

/// Renders a post's slides the way the exporter writes them (1080 px, the post's frame, text and info slides) into a
/// temporary folder, so the phone preview can compress them and the phone on the network can show them. Renders one
/// post at a time, because each one decodes full-size photos, and again only when the post has changed.
@MainActor @Observable
final class SlidePreviewCache {
    private let root: URL
    @ObservationIgnored private var finished: [String: [URL]] = [:]
    @ObservationIgnored private var running: [String: Task<[URL], Error>] = [:]
    @ObservationIgnored private var tail: Task<Void, Never>?
    @ObservationIgnored private var quitObserver: NSObjectProtocol?
    // The folders written for each post, so a new version of a post can sweep away the old ones.
    @ObservationIgnored private var folders: [Post.ID: [String: URL]] = [:]

    init() {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("autopost-preview", isDirectory: true)
        // Slides left by an earlier run are of posts that may have changed since.
        try? FileManager.default.removeItem(at: root)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        // The rendered slides are copies of the user's photos, so they do not outlast the app.
        let root = root
        quitObserver = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            try? FileManager.default.removeItem(at: root)
        }
    }

    /// The post's slide files in carousel order. With `firstPhotoOnly`, only the first photo is rendered, which is
    /// all a profile grid tile needs; the first file is then that photo's first slide.
    func slideURLs(for post: Post, settings: ExportSettings, cameraNames: [String: String], firstPhotoOnly: Bool = false) async throws -> [URL] {
        guard !post.photos.isEmpty else { return [] }
        let fingerprint = PostFingerprint.make(post, export: settings, cameraNames: cameraNames)
        let fullKey = "\(fingerprint)|all"
        let firstKey = "\(fingerprint)|first"
        if let urls = finished[fullKey] ?? (firstPhotoOnly ? finished[firstKey] : nil) { return urls }

        let key = firstPhotoOnly ? firstKey : fullKey
        if let task = running[fullKey] ?? running[key] { return try await task.value }

        var rendered = post
        if firstPhotoOnly { rendered.photos = [post.photos[0]] }
        var exportSettings = settings
        exportSettings.size = .instagram1080
        exportSettings.keepsMetadata = false
        let folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        exportSettings.destination = folder

        let previous = tail
        let task = Task<[URL], Error> {
            _ = await previous?.value
            return try await PostExporter.export(rendered, settings: exportSettings, cameraNames: cameraNames) { _ in }
        }
        tail = Task { _ = try? await task.value }
        running[key] = task
        defer { running[key] = nil }

        let urls = try await task.value
        finished[key] = urls
        var known = folders[post.id] ?? [:]
        // Folders of older versions of this post are no longer asked for.
        for (oldKey, oldFolder) in known where !oldKey.hasPrefix(fingerprint) {
            try? FileManager.default.removeItem(at: oldFolder)
            finished[oldKey] = nil
            known[oldKey] = nil
        }
        known[key] = folder
        folders[post.id] = known
        return urls
    }
}
