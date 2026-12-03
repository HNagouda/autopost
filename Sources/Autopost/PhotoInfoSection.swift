import AppKit
import AutopostCore
import SwiftUI

/// What the open photo's file says about itself: size, when and where it was taken, and with what. Read only.
struct PhotoInfoSection: View {
    let photo: Photo
    // Set while the open photo is an info slide: the rows that appear on it get a checkbox, and unticking one takes
    // that line off the slide.
    var hidden: Binding<Set<InfoField>>?

    @Environment(ThumbnailStore.self) private var thumbnails
    @Environment(LibraryStore.self) private var store
    @State private var info: PhotoInfo?
    @State private var isUnreadable = false

    var body: some View {
        Section {
            if let info {
                rows(info)
            } else if isUnreadable {
                Text("Could not read this file.").foregroundStyle(.secondary)
            } else {
                ProgressView().controlSize(.small)
            }
        } header: {
            Text(photo.isStack ? "Info for the top photo" : photo.isCanvas ? "Info for the first photo" : "Info")
        } footer: {
            if hidden != nil {
                Text("Untick a row to take it off the info slide. Where the photo was taken is never shown.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        // Reading the metadata touches the disk, which for a photo on a slow drive is worth keeping off the main thread.
        .task(id: photo.url) {
            let url = photo.url
            info = nil
            isUnreadable = false
            do {
                info = try await Task.detached { try PhotoInfo(url: url) }.value
            } catch {
                NSLog("Autopost: could not read metadata of %@: %@", url.path, error.localizedDescription)
                isUnreadable = true
            }
        }
    }

    /// A row of the section. On an info slide a row that can appear on it starts with a checkbox, and a row that is
    /// unticked is dimmed.
    @ViewBuilder
    private func row(_ title: String, _ value: String, field: InfoField? = nil) -> some View {
        if let hidden, let field {
            let isShown = !hidden.wrappedValue.contains(field)
            HStack(spacing: 8) {
                Toggle(title, isOn: Binding(
                    get: { isShown },
                    set: { shown in
                        if shown { hidden.wrappedValue.remove(field) } else { hidden.wrappedValue.insert(field) }
                    }
                ))
                .toggleStyle(.checkbox)
                .labelsHidden()
                .help(isShown ? "Shown on the info slide" : "Not on the info slide")
                LabeledContent(title, value: value)
                    .opacity(isShown ? 1 : 0.4)
            }
        } else {
            LabeledContent(title, value: value)
        }
    }

    @ViewBuilder
    private func rows(_ info: PhotoInfo) -> some View {
        let shot = photo.cameraSettings(exif: thumbnails.thumbnail(for: photo.url)?.exif ?? CameraSettings(), cameraNames: store.cameraNames)
        row("File", photo.url.lastPathComponent)
        row("Size", "\(Int(info.pixelSize.width)) × \(Int(info.pixelSize.height))  ·  \(info.megapixels.formatted(.number.precision(.fractionLength(1)))) MP", field: .size)
        row("Aspect ratio", info.ratioLabel)
        if let fileSize = info.fileSize {
            row("File size", Int64(fileSize).formatted(.byteCount(style: .file)))
        }
        if let taken = info.takenLabel {
            row("Taken", taken, field: .date)
        }
        if hidden != nil {
            // Each setting on its own row, so each can be switched off alone. Shown as the slide prints them.
            if let camera = shot.camera { row("Camera", camera, field: .camera) }
            if let lens = info.lens { row("Lens", lens, field: .lens) }
            if let aperture = shot.aperture { row("Aperture", aperture, field: .aperture) }
            if let shutter = shot.shutter { row("Shutter speed", shutter, field: .shutter) }
            if let iso = shot.iso { row("ISO", iso, field: .iso) }
            if let focal = shot.focalLength { row("Focal length", focal, field: .focalLength) }
        } else {
            if let camera = info.camera {
                row("Camera", camera)
            }
            if let lens = info.lens {
                row("Lens", lens)
            }
            if let exposure = exposure {
                row("Exposure", exposure)
            }
        }
        if let place = info.place {
            row("Place", place)
        }
        if let latitude = info.latitude, let longitude = info.longitude {
            LabeledContent("Location") {
                Text(Self.coordinateLabel(latitude: latitude, longitude: longitude))
                Button("Show in Maps", systemImage: "map") { Self.openInMaps(latitude: latitude, longitude: longitude) }
                    .labelStyle(.iconOnly).buttonStyle(.borderless)
                    .help("Open this spot in Maps")
            }
        }
    }

    /// "35mm  ·  ƒ/2  ·  1/250s  ·  ISO 100", straight from the file, before any settings typed for the caption.
    private var exposure: String? {
        var settings = thumbnails.thumbnail(for: photo.url)?.exif ?? CameraSettings()
        settings.camera = nil
        return settings.line
    }

    /// 46.3625, 14.0936 -> "46.3625° N, 14.0936° E".
    private static func coordinateLabel(latitude: Double, longitude: Double) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(4))
        let north = "\(abs(latitude).formatted(format))° \(latitude < 0 ? "S" : "N")"
        let east = "\(abs(longitude).formatted(format))° \(longitude < 0 ? "W" : "E")"
        return "\(north), \(east)"
    }

    private static func openInMaps(latitude: Double, longitude: Double) {
        guard let url = URL(string: "https://maps.apple.com/?ll=\(latitude),\(longitude)&q=Photo") else { return }
        NSWorkspace.shared.open(url)
    }
}
