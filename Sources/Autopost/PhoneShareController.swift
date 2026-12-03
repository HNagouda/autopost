import AutopostCore
import AppKit
import CoreGraphics
import Foundation
import Observation

/// Runs the phone preview server while the user shares, and holds the address and QR code to show.
@MainActor @Observable
final class PhoneShareController {
    private(set) var url: String?
    private(set) var qrCode: CGImage?
    private(set) var isStarting = false
    private(set) var failure: String?
    // Set when the Wi-Fi has no password, where the photos could be read by others on it.
    private(set) var isOnOpenWiFi = false

    @ObservationIgnored private var server: PhoneShareServer?
    @ObservationIgnored private var quitObserver: NSObjectProtocol?

    init() {
        // The server lives inside the app, so quitting ends the sharing; stop it cleanly rather than by dying.
        quitObserver = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    var isSharing: Bool { url != nil }

    /// Starts sharing, unless it already is. `handle` is read each time the page asks, so a changed handle shows up.
    func start(store: LibraryStore, previews: SlidePreviewCache, handle: @escaping @MainActor @Sendable () -> String) async {
        guard !isSharing, !isStarting else { return }
        isStarting = true
        failure = nil
        defer { isStarting = false }

        guard let host = LocalNetwork.ipv4Address() else {
            failure = "This Mac is not on a Wi-Fi or Ethernet network, so a phone cannot reach it."
            return
        }
        isOnOpenWiFi = LocalNetwork.isOpenWiFi() == true
        let token = PhoneShare.makeToken()
        let content = AppContent(store: store, previews: previews, handle: handle)
        let server = PhoneShareServer(token: token, content: content)
        do {
            let port = try await server.start(listeningOn: host)
            server.onFailure = { [weak self] in
                Task { @MainActor in
                    self?.stop()
                    self?.failure = "Sharing stopped unexpectedly. Press the QR button to start it again."
                }
            }
            let address = LocalNetwork.shareURL(host: host, port: port, token: token)
            self.server = server
            url = address
            qrCode = QRCode.image(for: address, pixelsPerModule: 6)
        } catch {
            server.stop()
            failure = "Could not start sharing: \(error.localizedDescription)"
            NSLog("Autopost: could not start the phone preview server: %@", String(describing: error))
        }
    }

    func stop() {
        server?.stop()
        server = nil
        url = nil
        qrCode = nil
    }
}

/// What the phone's page shows, taken from the open library on the main actor and rendered by the preview cache.
private struct AppContent: PhoneShareContent {
    let store: LibraryStore
    let previews: SlidePreviewCache
    let handle: @MainActor @Sendable () -> String

    func stateJSON() async -> Data {
        await MainActor.run {
            let state = PhoneShareState.make(library: store.library, selectedPostID: store.selectedPostID, handle: handle())
            return (try? JSONEncoder().encode(state)) ?? Data("{}".utf8)
        }
    }

    func slide(post: Int, index: Int, level: CompressionLevel) async -> Data? {
        let request: (post: Post, settings: ExportSettings, names: [String: String])? = await MainActor.run {
            let posts = PhoneShareState.visiblePosts(store.library)
            guard posts.indices.contains(post) else { return nil }
            return (posts[post], store.library.export, store.library.cameraNames)
        }
        guard let request else { return nil }
        // A profile tile only needs the first photo, so asking for slide 0 renders just that.
        guard let urls = try? await previews.slideURLs(for: request.post, settings: request.settings, cameraNames: request.names, firstPhotoOnly: index == 0),
              urls.indices.contains(index) else { return nil }
        let file = urls[index]
        return await Task.detached { InstagramCompression.data(forFileAt: file, level: level) }.value
    }
}
