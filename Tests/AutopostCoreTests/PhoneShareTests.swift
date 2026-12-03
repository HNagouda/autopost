import Foundation
import Testing

@testable import AutopostCore

// MARK: addresses

@Test func onlyHomeAndOfficeNetworkAddressesAreAllowedIn() {
    for address in ["192.168.1.20", "10.0.0.5", "172.16.4.4", "172.31.255.1", "169.254.10.10", "127.0.0.1", "::1", "fe80::1c2b:3d4e", "fd12:3456::1"] {
        #expect(PrivateNetwork.isPrivate(address), "\(address) should be allowed")
    }
    for address in ["8.8.8.8", "172.32.0.1", "172.15.0.1", "11.0.0.1", "193.168.1.1", "2001:db8::1", "", "garbage", "192.168.1"] {
        #expect(!PrivateNetwork.isPrivate(address), "\(address) should be refused")
    }
}

@Test func anInterfaceSuffixOrMappedAddressIsUnderstood() {
    #expect(PrivateNetwork.isPrivate("fe80::1%en0"))
    #expect(PrivateNetwork.isPrivate("::ffff:192.168.1.7"))
    #expect(!PrivateNetwork.isPrivate("::ffff:8.8.8.8"))
}

// MARK: routes

@Test func requestsAreRoutedOnlyWithTheRightCode() {
    let token = "abc123"

    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/", token: token) == .page)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123", token: token) == .page)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/state.json", token: token) == .state)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/slide/2/0?level=heavy&v=9", token: token) == .slide(post: 2, index: 0, level: .heavy))
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/slide/0/3", token: token) == .slide(post: 0, index: 3, level: .off))
    #expect(PhoneShareRoute.parse(method: "HEAD", target: "/abc123/", token: token) == .page)

    #expect(PhoneShareRoute.parse(method: "GET", target: "/", token: token) == .notFound)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/wrong/", token: token) == .notFound)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123x/", token: token) == .notFound)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/slide/-1/0", token: token) == .notFound)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/slide/x/0", token: token) == .notFound)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/../etc/passwd", token: token) == .notFound)
    #expect(PhoneShareRoute.parse(method: "GET", target: "/abc123/slide/0/0/extra", token: token) == .notFound)
    #expect(PhoneShareRoute.parse(method: "POST", target: "/abc123/", token: token) == .methodNotAllowed)
    #expect(PhoneShareRoute.parse(method: "DELETE", target: "/abc123/state.json", token: token) == .methodNotAllowed)
}

@Test func theCodeIsRandomAndLongEnoughToGuessNever() {
    let first = PhoneShare.makeToken(), second = PhoneShare.makeToken()

    #expect(first.count == 32)
    #expect(first != second)
    #expect(first.allSatisfy { $0.isHexDigit })
}

// MARK: state

private func library() -> (Library, [Post]) {
    var library = Library()
    var posts: [Post] = []
    for (index, ratio) in [AspectRatio.portrait4x5, .portrait4x5, .landscape16x9].enumerated() {
        var frame = FrameSettings(); frame.ratio = ratio
        var post = Post(name: "Post \(index + 1)", frame: frame)
        post.photos = index == 1 ? [] : [Photo(url: URL(fileURLWithPath: "/p\(index).jpg"))]
        if index == 2 { post.photos.append(Photo(url: URL(fileURLWithPath: "/q.jpg"))) }
        posts.append(post)
    }
    library.posts = posts
    return (library, posts)
}

@Test func theFeedStartsWithTheSelectedPostAndTheProfileWithTheNewest() {
    let (library, posts) = library()

    let state = PhoneShareState.make(library: library, selectedPostID: posts[2].id, handle: "kumo")

    #expect(state.posts.map(\.name) == ["Post 1", "Post 3"])
    #expect(state.feed == [1, 0])
    #expect(state.profile == [1, 0])
    #expect(state.handle == "kumo")
    #expect(state.posts[1].slides == 2)
}

@Test func theFeedShapeStaysWithinWhatInstagramShows() {
    let (library, posts) = library()

    let state = PhoneShareState.make(library: library, selectedPostID: posts[0].id, handle: "kumo")

    #expect(abs(state.posts[0].ratio - 0.8) < 0.001)
    #expect(state.posts[1].ratio <= InstagramFeed.widestRatio && state.posts[1].ratio > 1.7)
}

@Test func theVersionChangesWhenTheLibraryDoes() {
    var (library, posts) = library()
    let before = PhoneShareState.make(library: library, selectedPostID: posts[0].id, handle: "kumo")
    library.posts[0].frame.borderPercent += 2
    let after = PhoneShareState.make(library: library, selectedPostID: posts[0].id, handle: "kumo")

    #expect(before.version != after.version)
}

// MARK: server

private struct FakeContent: PhoneShareContent {
    func stateJSON() async -> Data { Data(#"{"ok":true}"#.utf8) }
    func slide(post: Int, index: Int, level: CompressionLevel) async -> Data? {
        post == 0 && index == 0 ? Data("JPEG-\(level.rawValue)".utf8) : nil
    }
}

private func fetch(_ url: URL, method: String = "GET") async throws -> (Int, Data, [String: String]) {
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.cachePolicy = .reloadIgnoringLocalCacheData
    let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
    let http = response as! HTTPURLResponse
    return (http.statusCode, data, Dictionary(uniqueKeysWithValues: http.allHeaderFields.compactMap { key, value in (key as? String).flatMap { k in (value as? String).map { (k.lowercased(), $0) } } }))
}

@Test func theServerAnswersOnlyToTheRightAddress() async throws {
    let server = PhoneShareServer(token: "tok", content: FakeContent())
    let port = try await server.start()
    defer { server.stop() }
    let base = "http://127.0.0.1:\(port)"

    let page = try await fetch(URL(string: "\(base)/tok/")!)
    #expect(page.0 == 200)
    #expect(page.2["content-type"]?.hasPrefix("text/html") == true)
    #expect(page.2["content-security-policy"] != nil)
    #expect(String(decoding: page.1, as: UTF8.self).contains("<!doctype html>"))

    let state = try await fetch(URL(string: "\(base)/tok/state.json")!)
    #expect(state.0 == 200 && String(decoding: state.1, as: UTF8.self) == #"{"ok":true}"#)
    #expect(state.2["cache-control"] == "no-store")

    let slide = try await fetch(URL(string: "\(base)/tok/slide/0/0?level=heavy")!)
    #expect(slide.0 == 200 && String(decoding: slide.1, as: UTF8.self) == "JPEG-heavy")
    #expect(slide.2["content-type"] == "image/jpeg")

    #expect(try await fetch(URL(string: "\(base)/tok/slide/5/0")!).0 == 404)
    #expect(try await fetch(URL(string: "\(base)/wrong/state.json")!).0 == 404)
    #expect(try await fetch(URL(string: "\(base)/")!).0 == 404)
    #expect(try await fetch(URL(string: "\(base)/tok/state.json")!, method: "POST").0 == 405)
}

@Test func aStoppedServerNoLongerAnswers() async throws {
    let server = PhoneShareServer(token: "tok", content: FakeContent())
    let port = try await server.start()
    server.stop()
    try await Task.sleep(for: .milliseconds(200))

    await #expect(throws: (any Error).self) { _ = try await fetch(URL(string: "http://127.0.0.1:\(port)/tok/state.json")!) }
}

// MARK: hardening

@Test func oneAddressCannotUseUpAllTheConnections() {
    var limiter = ConnectionLimiter(maxTotal: 6, maxPerAddress: 2)

    let first = limiter.admit("192.168.1.50"), second = limiter.admit("192.168.1.50"), third = limiter.admit("192.168.1.50")
    // The phone, on another address, still gets in.
    let phone = limiter.admit("192.168.1.20")
    limiter.release("192.168.1.50")
    let again = limiter.admit("192.168.1.50")

    #expect(first && second)
    #expect(!third)
    #expect(phone)
    #expect(again)
}

@Test func theTotalIsCappedAndSlotsAreGivenBack() {
    var limiter = ConnectionLimiter(maxTotal: 3, maxPerAddress: 3)

    let three = [limiter.admit("10.0.0.1"), limiter.admit("10.0.0.2"), limiter.admit("10.0.0.3")]
    let fourth = limiter.admit("10.0.0.4")
    limiter.release("10.0.0.2")
    let afterRelease = limiter.admit("10.0.0.4")
    // Releasing what was never admitted must not open extra room.
    limiter.release("10.0.0.99"); limiter.release("10.0.0.99")
    let extra = limiter.admit("10.0.0.5")

    #expect(three == [true, true, true])
    #expect(!fourth)
    #expect(afterRelease)
    #expect(!extra)
}

@Test func theCodeIsComparedWithoutStoppingAtTheFirstDifference() {
    #expect(PhoneShareRoute.tokensMatch("abcdef0123456789", "abcdef0123456789"))
    #expect(!PhoneShareRoute.tokensMatch("abcdef0123456789", "abcdef0123456788"))
    #expect(!PhoneShareRoute.tokensMatch("abcdef0123456789", "abcdef012345678"))
    #expect(!PhoneShareRoute.tokensMatch("", "abc"))
    #expect(!PhoneShareRoute.tokensMatch("", ""))
}

@Test func everyResponseCarriesTheHardeningHeaders() async throws {
    let server = PhoneShareServer(token: "tok", content: FakeContent())
    let port = try await server.start()
    defer { server.stop() }

    for path in ["/tok/", "/tok/state.json", "/tok/slide/0/0", "/missing"] {
        let response = try await fetch(URL(string: "http://127.0.0.1:\(port)\(path)")!)
        #expect(response.2["x-frame-options"] == "DENY", "\(path)")
        #expect(response.2["cross-origin-resource-policy"] == "same-origin", "\(path)")
        #expect(response.2["x-content-type-options"] == "nosniff", "\(path)")
    }
    let page = try await fetch(URL(string: "http://127.0.0.1:\(port)/tok/")!)
    let policy = page.2["content-security-policy"] ?? ""
    #expect(policy.contains("frame-ancestors 'none'") && policy.contains("base-uri 'none'") && policy.contains("form-action 'none'"))
}

@Test func theServerCanListenOnOneAddressOnly() async throws {
    let server = PhoneShareServer(token: "tok", content: FakeContent())
    let port = try await server.start(listeningOn: "127.0.0.1")
    defer { server.stop() }

    #expect(try await fetch(URL(string: "http://127.0.0.1:\(port)/tok/state.json")!).0 == 200)
}

@Test func theServerSaysSoWhenItStopsOnItsOwn() async throws {
    let server = PhoneShareServer(token: "tok", content: FakeContent())
    _ = try await server.start()
    let notified = Flag()
    server.onFailure = { notified.set() }
    server.simulateFailureForTesting()
    try await Task.sleep(for: .milliseconds(200))

    #expect(notified.value)
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false
    func set() { lock.lock(); flag = true; lock.unlock() }
    var value: Bool { lock.lock(); defer { lock.unlock() }; return flag }
}
