//
//  UITestMode.swift
//  CreatorOS
//
//  The launch arguments CreatorOSUITests passes, so every UI test starts
//  from a known state on mock data and never touches the network. Debug
//  builds only: Release builds don't compile this file's body, so the
//  arguments do nothing in a shipped app.
//
//  - `-uiTesting`: wipes this app's settings, stores, takes and token,
//    then uses the sample teammates (MockTeamEngine) so drafts are the same
//    on every Simulator, with or without Apple Intelligence. Their
//    answers arrive at once rather than word by word.
//  - `-uiTestSkipFirstRun`: marks the first run as done.
//  - `-uiTestSignedIn`: starts signed in to a pretend account. Its data
//    stays on this iPhone (no remote), and the auth routes it calls (/me,
//    sign-out, DELETE /account) are answered locally by UITestURLProtocol.
//

import Foundation

#if DEBUG
@MainActor
enum UITestMode {
    static let argument = "-uiTesting"
    static let skipFirstRunArgument = "-uiTestSkipFirstRun"
    static let signedInArgument = "-uiTestSignedIn"

    static let token = "ui-test-token"
    static let userID = "ui-test-user"

    static var isActive: Bool { arguments.contains(argument) }
    static var startsSignedIn: Bool { isActive && arguments.contains(signedInArgument) }

    private static var arguments: [String] { ProcessInfo.processInfo.arguments }

    /// Called first thing at launch, before any store is opened.
    static func prepareIfRequested() {
        guard isActive else { return }
        if let bundleID = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: bundleID)
        }
        let fileManager = FileManager.default
        var folders = [URL.applicationSupportDirectory, URL.cachesDirectory]
        if let group = AppGroup.containerURL { folders.append(group) }
        for folder in folders {
            let items = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for item in items where item.lastPathComponent != "Library" {
                try? fileManager.removeItem(at: item)
            }
        }
        TokenStore.delete()
        let defaults = UserDefaults.standard
        if arguments.contains(skipFirstRunArgument) {
            defaults.set(true, forKey: FirstRun.completedKey)
            defaults.set(true, forKey: FirstRun.interviewOfferedKey)
        }
        if startsSignedIn {
            try? TokenStore.save(token)
            defaults.set(userID, forKey: AuthSession.ownerKey)
        }
    }

    /// Answers the auth routes without the network.
    static func authClient() -> AuthClient {
        let configuration = LiveCreatorAPI.defaultConfiguration()
        configuration.protocolClasses = [UITestURLProtocol.self]
        return AuthClient(configuration: configuration)
    }

    /// The pretend account's data lives only on this iPhone.
    static func accountAPI() -> CachedCreatorAPI {
        CachedCreatorAPI(store: .account, remote: nil, passthrough: MockCreatorAPI.shared)
    }
}

/// Canned answers for the auth routes the pretend account calls. Anything
/// else fails as if offline.
nonisolated final class UITestURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let path = url.path()
        let body: String?
        switch (request.httpMethod ?? "GET", path) {
        case ("GET", let path) where path.hasSuffix("/api/v1/me"):
            body = #"{"user":{"id":"ui-test-user","name":"Test Creator","email":"creator@example.com","image":null},"workspace":null,"youtubeConnected":false}"#
        case ("POST", let path) where path.hasSuffix("/api/auth/sign-out"):
            body = "{}"
        case ("DELETE", let path) where path.hasSuffix("/api/v1/account"):
            body = #"{"success":true}"#
        default:
            body = nil
        }
        guard let body, let response = HTTPURLResponse(
            url: url, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"]
        ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
#endif
