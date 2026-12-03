import Foundation
import Network

/// Where the phone's page gets what it shows. Implemented by the app, which renders the slides.
public protocol PhoneShareContent: Sendable {
    func stateJSON() async -> Data
    /// The slide as JPEG bytes at the given compression level, or nil when there is no such slide.
    func slide(post: Int, index: Int, level: CompressionLevel) async -> Data?
}

/// Decides which connections to take: at most `maxTotal` at once, and at most `maxPerAddress` from any one address,
/// so a single device on the network cannot hold every slot and shut the phone out.
struct ConnectionLimiter {
    let maxTotal: Int
    let maxPerAddress: Int
    private var total = 0
    private var perAddress: [String: Int] = [:]

    init(maxTotal: Int, maxPerAddress: Int) {
        self.maxTotal = maxTotal
        self.maxPerAddress = maxPerAddress
    }

    mutating func admit(_ address: String) -> Bool {
        guard total < maxTotal, perAddress[address, default: 0] < maxPerAddress else { return false }
        total += 1
        perAddress[address, default: 0] += 1
        return true
    }

    mutating func release(_ address: String) {
        guard let count = perAddress[address], count > 0 else { return }
        total -= 1
        perAddress[address] = count == 1 ? nil : count - 1
    }
}

/// A small web server for the local network that shows the phone preview on a real phone. It answers only
/// requests whose address starts with a random code, only from home or office network addresses, and only to
/// GET: there is nothing on it to change or to browse.
public final class PhoneShareServer: @unchecked Sendable {
    private static let maxConnections = 24
    // A phone opens a handful of connections at once for the slides on screen; one device never needs more than this.
    private static let maxConnectionsPerAddress = 10
    private static let maxRequestBytes = 16 * 1024
    // A phone sends its request at once, so a connection that has not finished one by now is idle or hostile.
    private static let requestTimeout = 5.0
    private static let connectionLifetime = 30.0

    public let token: String
    private let content: PhoneShareContent
    private let allowsOnlyPrivateAddresses: Bool
    private let queue = DispatchQueue(label: "autopost.phone-share")
    private let lock = NSLock()
    private var listener: NWListener?
    private var limiter = ConnectionLimiter(maxTotal: PhoneShareServer.maxConnections, maxPerAddress: PhoneShareServer.maxConnectionsPerAddress)
    private var failureHandler: (@Sendable () -> Void)?

    /// Called when the server stops without being asked to, so whoever shows "sharing" can stop showing it.
    public var onFailure: (@Sendable () -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return failureHandler }
        set { lock.lock(); failureHandler = newValue; lock.unlock() }
    }

    public init(token: String, content: PhoneShareContent, allowsOnlyPrivateAddresses: Bool = true) {
        self.token = token
        self.content = content
        self.allowsOnlyPrivateAddresses = allowsOnlyPrivateAddresses
    }

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func claim() -> Bool { lock.lock(); defer { lock.unlock() }; if done { return false }; done = true; return true }
    }

    /// Starts listening on a free port and returns it. With `host`, only that address answers, such as the Wi-Fi's;
    /// the other networks the Mac is on (a VPN, a virtual machine) do not see the server at all.
    public func start(listeningOn host: String? = nil) async throws -> UInt16 {
        let listener = try makeListener(host: host)
        let once = Once()
        return try await withCheckedThrowingContinuation { continuation in
            listener.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    if once.claim() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                case .failed(let error):
                    if once.claim() { continuation.resume(throwing: error) } else { self?.handleListenerFailure() }
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
            listener.start(queue: queue)
        }
    }

    private func makeListener(host: String?) throws -> NWListener {
        let parameters = NWParameters.tcp
        if let host { parameters.requiredLocalEndpoint = .hostPort(host: NWEndpoint.Host(host), port: .any) }
        let listener = try NWListener(using: parameters)
        lock.lock(); defer { lock.unlock() }
        self.listener = listener
        return listener
    }

    private func handleListenerFailure() {
        stop()
        onFailure?()
    }

    func simulateFailureForTesting() { handleListenerFailure() }

    public func stop() {
        lock.lock(); let current = listener; listener = nil; lock.unlock()
        current?.cancel()
    }

    // MARK: connections

    /// What the server knows about one connection while it waits for the request.
    private final class Pending: @unchecked Sendable {
        var hasRequest = false
    }

    private func accept(_ connection: NWConnection) {
        guard let address = remoteAddress(of: connection), isAllowed(address), reserve(address) else { connection.cancel(); return }
        connection.stateUpdateHandler = { [weak self] state in
            if case .cancelled = state { self?.release(address) }
        }
        connection.start(queue: queue)
        let pending = Pending()
        // A device that connects and says nothing must not keep a slot.
        queue.asyncAfter(deadline: .now() + Self.requestTimeout) { if !pending.hasRequest { connection.cancel() } }
        queue.asyncAfter(deadline: .now() + Self.connectionLifetime) { connection.cancel() }
        read(connection, buffer: Data(), pending: pending)
    }

    private func remoteAddress(of connection: NWConnection) -> String? {
        guard case .hostPort(let host, _) = connection.endpoint else { return nil }
        return "\(host)".split(separator: "%", maxSplits: 1).first.map(String.init)
    }

    private func isAllowed(_ address: String) -> Bool {
        !allowsOnlyPrivateAddresses || PrivateNetwork.isPrivate(address)
    }

    private func reserve(_ address: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return limiter.admit(address)
    }

    private func release(_ address: String) {
        lock.lock(); limiter.release(address); lock.unlock()
    }

    private func read(_ connection: NWConnection, buffer: Data, pending: Pending) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            var received = buffer
            if let data { received.append(data) }
            if let end = received.range(of: Data("\r\n\r\n".utf8)) {
                pending.hasRequest = true
                self.respond(to: Data(received[..<end.lowerBound]), on: connection)
            } else if received.count > Self.maxRequestBytes || error != nil || isComplete {
                connection.cancel()
            } else {
                self.read(connection, buffer: received, pending: pending)
            }
        }
    }

    // MARK: responses

    private func respond(to head: Data, on connection: NWConnection) {
        let line = String(decoding: head, as: UTF8.self).split(separator: "\r\n", maxSplits: 1).first.map(String.init) ?? ""
        let words = line.split(separator: " ").map(String.init)
        guard words.count == 3, words[2].hasPrefix("HTTP/") else { connection.cancel(); return }
        let (method, target) = (words[0], words[1])
        let route = PhoneShareRoute.parse(method: method, target: target, token: token)
        let headOnly = method == "HEAD"

        Task {
            switch route {
            case .page:
                self.send(connection, 200, "text/html; charset=utf-8", Data(PhoneSharePage.html.utf8), headOnly: headOnly, isPage: true)
            case .state:
                self.send(connection, 200, "application/json", await self.content.stateJSON(), headOnly: headOnly)
            case .slide(let post, let index, let level):
                if let data = await self.content.slide(post: post, index: index, level: level) {
                    self.send(connection, 200, "image/jpeg", data, headOnly: headOnly)
                } else {
                    self.send(connection, 404, "text/plain", Data("Not found".utf8), headOnly: headOnly)
                }
            case .notFound:
                self.send(connection, 404, "text/plain", Data("Not found".utf8), headOnly: headOnly)
            case .methodNotAllowed:
                self.send(connection, 405, "text/plain", Data("Method not allowed".utf8), headOnly: headOnly)
            }
        }
    }

    private func send(_ connection: NWConnection, _ status: Int, _ type: String, _ body: Data, headOnly: Bool, isPage: Bool = false) {
        let reason = [200: "OK", 404: "Not Found", 405: "Method Not Allowed"][status] ?? "OK"
        var lines = [
            "HTTP/1.1 \(status) \(reason)",
            "Content-Type: \(type)",
            "Content-Length: \(body.count)",
            "Cache-Control: no-store",
            "X-Content-Type-Options: nosniff",
            "Referrer-Policy: no-referrer",
            "X-Frame-Options: DENY",
            "Cross-Origin-Resource-Policy: same-origin",
            "Connection: close",
        ]
        if isPage {
            lines.append("Content-Security-Policy: default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
        }
        var response = Data((lines.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        if !headOnly { response.append(body) }
        connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
    }
}
