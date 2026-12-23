//
//  AuthClient.swift
//  CreatorOS
//
//  Talks to Better Auth for native sign-in, sign-out and account deletion.
//  Only exchanges credentials for a bearer token; AuthSession stores it.
//
//  Server contract (web repo):
//
//    POST /api/auth/sign-in/email  {"email","password","rememberMe":true}
//         Better Auth's own route. Needs the `bearer()` plugin in
//         src/lib/auth.ts so the response carries a `set-auth-token` header.
//    POST /api/auth/sign-out       Bearer token. Ends that session.
//
//    GET  /api/v1/auth/mobile/{google|discord}?state=<nonce>
//         Opened in ASWebAuthenticationSession. Starts Better Auth's social
//         sign-in for that provider in that browser; when it finishes,
//         redirects to
//         creatoros://auth-callback?token=<bearer token>&state=<nonce>
//         or, on failure, creatoros://auth-callback?error=<message>&state=<nonce>
//
//    DELETE /api/v1/account        Bearer token. Same as the web's
//         deleteAccount() server action (revoke Google, delete the user).
//

import Foundation

nonisolated struct AuthClient: Sendable {

    /// The custom URL scheme social sign-in returns to. Only the
    /// ASWebAuthenticationSession that started the sign-in receives it, so
    /// it isn't registered in Info.plist (no other app or link can open it).
    static let callbackScheme = "creatoros"

    private let siteURL: URL
    private let session: URLSession

    init(
        siteURL: URL = AppConfig.siteURL,
        configuration: URLSessionConfiguration = LiveCreatorAPI.defaultConfiguration()
    ) {
        self.siteURL = siteURL
        session = URLSession(configuration: configuration)
    }

    // MARK: Email and password

    /// Returns the bearer token for a verified account.
    func signIn(email: String, password: String) async throws -> String {
        struct Body: Encodable {
            let email: String
            let password: String
            let rememberMe = true
        }
        struct Response: Decodable {
            let token: String?
        }

        let url = siteURL.appending(path: "api/auth/sign-in/email")
        let body = try JSONEncoder().encode(Body(email: email, password: password))
        let (data, http) = try await send(url: url, method: "POST", body: body)

        switch http.statusCode {
        case 200..<300:
            // The bearer plugin's header is the token to use; the body's
            // `token` is the same session, kept as a fallback.
            if let header = http.value(forHTTPHeaderField: "set-auth-token"), !header.isEmpty {
                return header
            }
            if let token = (try? JSONDecoder().decode(Response.self, from: data))?.token, !token.isEmpty {
                return token
            }
            throw AuthError.unexpectedResponse
        case 401, 400:
            throw AuthError.invalidCredentials
        case 403 where Self.errorCode(in: data) == "EMAIL_NOT_VERIFIED":
            throw AuthError.emailNotVerified
        case 429:
            throw AuthError.rateLimited
        default:
            throw AuthError.server
        }
    }

    // MARK: Google and Discord

    /// The page ASWebAuthenticationSession opens. `state` comes back in the
    /// callback and must match, so a stray callback can't sign anyone in.
    func socialSignInURL(for provider: SocialProvider, state: String) -> URL {
        siteURL
            .appending(path: "api/v1/auth/mobile")
            .appending(component: provider.rawValue)
            .appending(queryItems: [URLQueryItem(name: "state", value: state)])
    }

    /// Reads the token out of creatoros://auth-callback?token=…&state=…
    static func token(
        fromCallback url: URL, provider: SocialProvider, expectedState: String
    ) throws -> String {
        guard url.scheme == callbackScheme,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        else { throw AuthError.unexpectedResponse }
        let value = { (name: String) in items.first { $0.name == name }?.value }

        guard value("state") == expectedState else {
            throw AuthError.unexpectedResponse
        }
        if let token = value("token"), !token.isEmpty {
            return token
        }
        throw AuthError.socialFailed(provider, value("error"))
    }

    // MARK: Signed-in actions

    /// Ends the session on the server. Best effort: the app forgets the
    /// token either way, so a failure here never leaves you signed in.
    func signOut(token: String) async {
        let url = siteURL.appending(path: "api/auth/sign-out")
        _ = try? await send(url: url, method: "POST", body: Data("{}".utf8), token: token)
    }

    /// Permanently deletes the account and everything in it.
    func deleteAccount(token: String) async throws {
        let url = AppConfig.apiBaseURL.appending(path: "account")
        let (_, http) = try await send(url: url, method: "DELETE", body: nil, token: token)
        switch http.statusCode {
        case 200..<300: return
        case 401: throw AuthError.sessionExpired
        default: throw AuthError.server
        }
    }

    /// Who the token belongs to (GET /api/v1/me): the id, so the app can
    /// tell whether the cached account data on this iPhone is theirs, and
    /// the name for Home's greeting (nil when the account has none).
    func currentUser(token: String) async throws -> CurrentUser {
        struct Me: Decodable {
            let user: CurrentUser
        }
        let url = AppConfig.apiBaseURL.appending(path: "me")
        let (data, http) = try await send(url: url, method: "GET", body: nil, token: token)
        switch http.statusCode {
        case 200..<300:
            guard let me = try? JSONDecoder().decode(Me.self, from: data) else { throw AuthError.unexpectedResponse }
            return me.user
        case 401: throw AuthError.sessionExpired
        default: throw AuthError.server
        }
    }

    // MARK: Transport

    private func send(
        url: URL, method: String, body: Data?, token: String? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch is URLError {
            throw AuthError.offline
        }
        guard let http = response as? HTTPURLResponse else {
            throw AuthError.unexpectedResponse
        }
        return (data, http)
    }

    /// Better Auth errors look like {"code": "EMAIL_NOT_VERIFIED", "message": …}.
    private static func errorCode(in data: Data) -> String? {
        struct ErrorBody: Decodable { let code: String? }
        return (try? JSONDecoder().decode(ErrorBody.self, from: data))?.code
    }
}

/// Sign-in providers that run in the system browser sheet. Raw values are
/// Better Auth's provider ids and the route's last path segment.
nonisolated enum SocialProvider: String, CaseIterable, Identifiable, Sendable {
    case google, discord

    var id: String { rawValue }

    var name: String {
        switch self {
        case .google: "Google"
        case .discord: "Discord"
        }
    }
}

nonisolated enum AuthError: LocalizedError, Equatable {
    case invalidCredentials
    case emailNotVerified
    case rateLimited
    case offline
    case server
    case sessionExpired
    /// The Google or Discord round trip came back without a token. The
    /// server's message, when it sent one, is shown as is.
    case socialFailed(SocialProvider, String?)
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            "That email and password don't match a CreatorOS account."
        case .emailNotVerified:
            "Verify your email first. Open the link CreatorOS sent you, then sign in."
        case .rateLimited:
            "Too many attempts. Wait a minute, then try again."
        case .offline:
            "You're offline. Check your connection and try again."
        case .server:
            "CreatorOS is having trouble right now. Try again in a moment."
        case .sessionExpired:
            "Your session has expired. Sign in again, then try once more."
        case .socialFailed(let provider, let message):
            message ?? "\(provider.name) sign-in didn't finish. Try again."
        case .unexpectedResponse:
            "Something went wrong signing in. Try again."
        }
    }
}

/// The signed-in person, from GET /me's `user`. Other keys are ignored.
nonisolated struct CurrentUser: Decodable, Hashable, Sendable {
    let id: String
    let name: String?
}
