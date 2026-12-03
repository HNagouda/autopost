import Foundation

/// The things an info slide can show, each of which the user can switch off. The first four are the shot's
/// settings, printed large; the rest are the gear and the file.
public enum InfoField: String, Codable, CaseIterable, Sendable {
    case aperture, shutter, iso, focalLength, camera, lens, date, size

    public var label: String {
        switch self {
        case .aperture: "Aperture"
        case .shutter: "Shutter speed"
        case .iso: "ISO"
        case .focalLength: "Focal length"
        case .camera: "Camera"
        case .lens: "Lens"
        case .date: "Date"
        case .size: "Size in pixels"
        }
    }

    /// The SF Symbol drawn in front of the value.
    public var symbol: String {
        switch self {
        case .aperture: "camera.aperture"
        case .shutter: "timer"
        case .iso: "film"
        case .focalLength: "scope"
        case .camera: "camera"
        case .lens: "circle.circle"
        case .date: "calendar"
        case .size: "aspectratio"
        }
    }

    var isHeadline: Bool { [.aperture, .shutter, .iso, .focalLength].contains(self) }
}

/// How an info slide is drawn: the font of its text, the colours of the text and the symbols, and the colour of the
/// shade over the photo behind them.
public struct InfoStyle: Codable, Hashable, Sendable {
    public var fontFamily = TextBox.systemFontFamily
    public var textColor = FrameColor.white
    public var iconColor = FrameColor.white
    public var backdropColor = FrameColor(red: 0, green: 0, blue: 0)

    public init() {}

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = InfoStyle()
        fontFamily = try container.decode(.fontFamily, default: defaults.fontFamily)
        textColor = try container.decode(.textColor, default: defaults.textColor)
        iconColor = try container.decode(.iconColor, default: defaults.iconColor)
        backdropColor = try container.decode(.backdropColor, default: defaults.backdropColor)
    }
}

/// One line of the info slide: a symbol and what it says.
public struct InfoRow: Equatable, Sendable {
    public var symbol: String
    public var text: String
}

/// What the info slide prints: the shot's settings in large type, then the gear and the file in smaller type.
/// Rows the photo has no data for are left out, and neither a place nor a position is ever printed.
public struct InfoCard: Equatable, Sendable {
    public var headline: [InfoRow]
    public var details: [InfoRow]
    public var style = InfoStyle()

    public var isEmpty: Bool { headline.isEmpty && details.isEmpty }

    /// `settings` are the camera settings as the caption prints them, with the camera already named; `info` is the
    /// file's own metadata, nil when it could not be read.
    public static func make(settings: CameraSettings, info: PhotoInfo?, hidden: Set<InfoField> = [], style: InfoStyle = InfoStyle()) -> InfoCard {
        let values: [InfoField: String?] = [
            .aperture: settings.aperture, .shutter: settings.shutter, .iso: settings.iso, .focalLength: settings.focalLength,
            .camera: settings.camera, .lens: info?.lens, .date: info.flatMap(dateLabel), .size: info.map(sizeLabel),
        ]
        func rows(headline: Bool) -> [InfoRow] {
            InfoField.allCases.filter { $0.isHeadline == headline && !hidden.contains($0) }.compactMap { field in
                guard let text = values[field]??.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
                return InfoRow(symbol: field.symbol, text: text)
            }
        }
        return InfoCard(headline: rows(headline: true), details: rows(headline: false), style: style)
    }

    /// 19.10.2026, as the camera's clock read it.
    private static func dateLabel(_ info: PhotoInfo) -> String? {
        guard let takenAt = info.takenAt else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter.string(from: takenAt)
    }

    /// 6431 × 4289 px (27.6 MP): the pixels, then what they come to in megapixels.
    private static func sizeLabel(_ info: PhotoInfo) -> String {
        let megapixels = info.megapixels.formatted(.number.precision(.fractionLength(1)))
        return "\(Int(info.pixelSize.width)) × \(Int(info.pixelSize.height)) px (\(megapixels) MP)"
    }
}
