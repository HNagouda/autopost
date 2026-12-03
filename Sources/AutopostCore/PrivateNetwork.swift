import Foundation

/// Which addresses belong to a home or office network, as opposed to the internet. The phone preview refuses
/// everyone else, so a photo is never served to a stranger even if the port were reachable from outside.
public enum PrivateNetwork {
    public static func isPrivate(_ address: String) -> Bool {
        var host = address.split(separator: "%", maxSplits: 1).first.map(String.init) ?? address
        host = host.lowercased()
        if host.hasPrefix("::ffff:"), host.dropFirst(7).contains(".") { host = String(host.dropFirst(7)) }
        if host.contains(":") { return isPrivateIPv6(host) }
        return isPrivateIPv4(host)
    }

    private static func isPrivateIPv4(_ host: String) -> Bool {
        let parts = host.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count == 4, parts.allSatisfy({ $0 != nil && (0...255).contains($0!) }), let a = parts[0], let b = parts[1] else { return false }
        switch a {
        case 10, 127: return true
        case 172: return (16...31).contains(b)
        case 192: return b == 168
        case 169: return b == 254
        default: return false
        }
    }

    private static func isPrivateIPv6(_ host: String) -> Bool {
        if host == "::1" { return true }
        guard let first = host.split(separator: ":", omittingEmptySubsequences: true).first, let value = UInt16(first, radix: 16) else { return false }
        // fe80::/10 is link-local, fc00::/7 is the private range.
        return (value & 0xFFC0) == 0xFE80 || (value & 0xFE00) == 0xFC00
    }
}
