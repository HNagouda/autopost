import Foundation
import Security

public enum PhoneShare {
    /// 128 random bits as 32 hex digits. It is the first part of every address, so only someone holding the QR
    /// code (or the link) can load anything.
    public static func makeToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        if SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) != errSecSuccess {
            bytes = (0..<16).map { _ in UInt8.random(in: 0...255) }
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
}

/// What a request on the phone preview server asks for.
public enum PhoneShareRoute: Equatable, Sendable {
    case page
    case state
    case slide(post: Int, index: Int, level: CompressionLevel)
    case notFound
    case methodNotAllowed

    /// `target` is the request line's path and query, such as `/<code>/slide/0/1?level=light`.
    public static func parse(method: String, target: String, token: String) -> PhoneShareRoute {
        guard method == "GET" || method == "HEAD" else { return .methodNotAllowed }
        let pieces = target.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let path = String(pieces.first ?? "")
        let query = pieces.count > 1 ? String(pieces[1]) : ""
        guard !path.contains(".."), !path.contains("//") else { return .notFound }

        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard let first = parts.first, tokensMatch(first, token) else { return .notFound }
        let rest = Array(parts.dropFirst())
        if rest.isEmpty { return .page }
        if rest == ["state.json"] { return .state }
        if rest.count == 3, rest[0] == "slide" {
            guard let post = nonNegative(rest[1]), let index = nonNegative(rest[2]) else { return .notFound }
            return .slide(post: post, index: index, level: CompressionLevel(name: parameter("level", in: query)))
        }
        return .notFound
    }

    /// Compares the whole code every time, so how long the answer takes does not say how many characters were right.
    public static func tokensMatch(_ given: String, _ expected: String) -> Bool {
        let (a, b) = (Array(given.utf8), Array(expected.utf8))
        guard !b.isEmpty else { return false }
        var difference = a.count ^ b.count
        for index in 0..<max(a.count, b.count) {
            difference |= Int(index < a.count ? a[index] : 0) ^ Int(index < b.count ? b[index] : 0)
        }
        return difference == 0
    }

    private static func nonNegative(_ text: String) -> Int? {
        Int(text).flatMap { $0 >= 0 ? $0 : nil }
    }

    private static func parameter(_ name: String, in query: String) -> String? {
        for pair in query.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            if kv.count == 2, kv[0] == name { return String(kv[1]) }
        }
        return nil
    }
}
