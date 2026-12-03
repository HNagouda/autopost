import Foundation

/// The names photographers use for the cameras the EXIF knows only by a code, such as ILCE-7RM6 for the Sony A7R VI.
/// The names the user types in the post settings are checked first; these are what is left when none matches.
public enum CameraModelNames {
    private static let names: [String: String] = [
        "ILCE-7RM6": "Sony A7R VI",
        "ILCE-7M5": "Sony A7 V",
        "X-T5": "Fujifilm X-T5",
        "X-T4": "Fujifilm X-T4",
        "X-T2": "Fujifilm X-T2",
        "X100VI": "Fujifilm X100VI",
        "GFX100S": "Fujifilm GFX 100S",
        "GFX100S II": "Fujifilm GFX 100S II",
        "L2D-20C": "DJI Mavic 3 Classic",
    ]

    public static func name(for model: String) -> String? {
        names[model.trimmingCharacters(in: .whitespaces).uppercased()]
    }
}
