//
//  StubURLProtocol.swift
//  CreatorOSTests
//
//  Serves canned responses to LiveCreatorAPI so its decoding and error
//  handling run without a network. Each test gets its own host
//  (`StubServer`), so tests can run in parallel without sharing routes.
//

import Foundation
@testable import CreatorOS

/// One canned answer: a status and a JSON body, or a transport failure.
nonisolated enum StubResponse: Sendable {
    case json(Int, String)
    case failure(URLError.Code)
}

/// A request the stub received, for checking what the app sent.
nonisolated struct StubRequest: Sendable {
    let method: String
    /// Decoded path, as routes are written.
    let path: String
    /// The path as sent on the wire.
    let encodedPath: String
    let authorization: String?
    let contentType: String?
    let body: Data?

    var bodyObject: [String: Any]? {
        body.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    }
}

/// A fake CreatorOS server on its own host. Routes are "METHOD /path",
/// for example "GET /api/v1/ideas".
nonisolated final class StubServer: Sendable {
    let host = "stub-\(UUID().uuidString.lowercased()).invalid"

    var baseURL: URL { URL(string: "https://\(host)/api/v1")! }

    init(_ routes: [String: StubResponse]) {
        StubURLProtocol.register(host: host, routes: routes)
    }

    var requests: [StubRequest] { StubURLProtocol.requests(for: host) }

    /// A LiveCreatorAPI pointed at this server, with no real network.
    func api(
        token: String? = "test-token",
        onUnauthorized: @escaping @Sendable (String) async -> Void = { _ in }
    ) -> LiveCreatorAPI {
        let configuration = LiveCreatorAPI.defaultConfiguration()
        configuration.protocolClasses = [StubURLProtocol.self]
        return LiveCreatorAPI(
            baseURL: baseURL,
            configuration: configuration,
            token: { token },
            onUnauthorized: onUnauthorized
        )
    }
}

nonisolated final class StubURLProtocol: URLProtocol, @unchecked Sendable {

    private static let lock = NSLock()
    nonisolated(unsafe) private static var routes: [String: [String: StubResponse]] = [:]
    nonisolated(unsafe) private static var received: [String: [StubRequest]] = [:]

    static func register(host: String, routes newRoutes: [String: StubResponse]) {
        lock.withLock { routes[host] = newRoutes }
    }

    static func requests(for host: String) -> [StubRequest] {
        lock.withLock { received[host] ?? [] }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, let host = url.host() else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let method = request.httpMethod ?? "GET"
        let path = url.path(percentEncoded: false)
        let stubRequest = StubRequest(
            method: method,
            path: path,
            encodedPath: url.path(percentEncoded: true),
            authorization: request.value(forHTTPHeaderField: "Authorization"),
            contentType: request.value(forHTTPHeaderField: "Content-Type"),
            body: request.httpBody ?? request.httpBodyStream.map(Self.read)
        )
        let response = Self.lock.withLock {
            Self.received[host, default: []].append(stubRequest)
            return Self.routes[host]?["\(method) \(path)"]
        } ?? .json(404, #"{"error":"Not found"}"#)

        switch response {
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case .json(let status, let body):
            let http = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"]
            )!
            client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
