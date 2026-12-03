import CoreWLAN
import Darwin
import Foundation

public enum LocalNetwork {
    /// The Mac's address on the Wi-Fi or Ethernet it is connected to, if it has one on a private network.
    public static func ipv4Address() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }

        var candidates: [(name: String, address: String)] = []
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = pointer.pointee
            guard let socket = interface.ifa_addr, socket.pointee.sa_family == UInt8(AF_INET) else { continue }
            let flags = Int32(interface.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }
            let name = String(cString: interface.ifa_name)
            guard name.hasPrefix("en") else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(socket, socklen_t(socket.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let address = String(cString: host)
            if PrivateNetwork.isPrivate(address) { candidates.append((name, address)) }
        }
        // en0 is the Wi-Fi on a laptop; otherwise the first one found.
        return (candidates.first { $0.name == "en0" } ?? candidates.first)?.address
    }

    /// True when the Mac's Wi-Fi is an open network, where anyone nearby can read what is sent over it. nil when it
    /// cannot tell, such as on Ethernet.
    public static func isOpenWiFi() -> Bool? {
        guard let interface = CWWiFiClient.shared().interface(), interface.powerOn() else { return nil }
        switch interface.security() {
        case .none: return true
        case .unknown: return nil
        default: return false
        }
    }

    public static func shareURL(host: String, port: UInt16, token: String) -> String {
        "http://\(host):\(port)/\(token)/"
    }
}
