import AutopostCore
import SwiftUI

/// The QR code that opens the preview on a phone, and what to know about it.
struct PhoneShareSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryStore.self) private var store
    @Environment(SlidePreviewCache.self) private var previews
    @Environment(PhoneShareController.self) private var share
    @Environment(InstagramAccount.self) private var instagram
    @AppStorage("phoneHandle") private var handle = "your.handle"

    var body: some View {
        VStack(spacing: 16) {
            Text("Show on your phone").font(.title2.bold())

            if let qr = share.qrCode, let url = share.url {
                Image(decorative: qr, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 240, height: 240)
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Text(url)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                if share.isOnOpenWiFi {
                    Label("This Wi-Fi has no password. Others on it could read what is shown. Use a trusted network.", systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Label("Point the phone's camera at the code and open the link.", systemImage: "camera.viewfinder")
                    Label("The phone and this Mac must be on the same Wi-Fi.", systemImage: "wifi")
                    Label("For full screen: Share, then Add to Home Screen.", systemImage: "arrow.up.forward.app")
                    Label("Only devices on this network can open it, only with this code, and only while sharing is on. The connection is not encrypted, so use your own Wi-Fi.", systemImage: "lock")
                    Label("Sharing stops when you quit Autopost or close its window, or when the Mac sleeps. Next time you will get a new code to scan, so an old Home Screen icon will not open.", systemImage: "power")
                }
                .font(.callout)
                .labelStyle(.titleAndIcon)
                HStack {
                    Button("Stop Sharing", role: .destructive) {
                        share.stop()
                        dismiss()
                    }
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.defaultAction)
                }
            } else if let failure = share.failure {
                Label(failure, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                HStack {
                    Button("Try Again") { Task { await begin() } }
                    Button("Close") { dismiss() }
                }
            } else {
                ProgressView("Starting…")
            }
        }
        .padding(24)
        .frame(width: 400)
        .task { await begin() }
    }

    private func begin() async {
        let instagram = instagram
        await share.start(store: store, previews: previews) {
            instagram.profile?.username ?? UserDefaults.standard.string(forKey: "phoneHandle") ?? "your.handle"
        }
    }
}
