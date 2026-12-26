//
//  SignInModel.swift
//  CreatorOS
//
//  Email and password validation, and the ways to get a bearer token:
//  Better Auth's email sign-in, Google or Discord through
//  ASWebAuthenticationSession, or Sign in with Apple (behind
//  FeatureFlags.signInWithAppleBuildEnabled, off).
//  Either way the token goes to AuthSession, which keeps it in the Keychain.
//

import AuthenticationServices
import CryptoKit
import Foundation

@Observable
@MainActor
final class SignInModel {

    enum Method: Equatable {
        case email
        case social(SocialProvider)
        case apple
    }

    /// Opens the web sign-in page and returns the callback URL. The view
    /// passes SwiftUI's webAuthenticationSession; previews pass a stub.
    typealias WebAuthenticate = @MainActor (_ url: URL, _ callbackScheme: String) async throws -> URL

    var email = ""
    var password = ""
    /// Which sign-in is in flight; nil when idle.
    private(set) var inProgress: Method?
    /// A failure from the server or the Google or Discord round trip.
    var errorMessage: String?
    /// Field errors appear only after the first submit attempt, never while
    /// the person is still typing.
    private(set) var hasAttemptedSubmit = false

    private let client: AuthClient
    private let session: AuthSession
    /// The raw nonce for the Apple request in flight. Apple gets its
    /// SHA-256; the server gets this, and checks they match.
    private var appleNonce: String?

    init(client: AuthClient = AuthClient(), session: AuthSession? = nil) {
        self.client = client
        self.session = session ?? .shared
    }

    var isBusy: Bool { inProgress != nil }

    // MARK: Validation

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var emailIssue: String? {
        guard hasAttemptedSubmit else { return nil }
        if trimmedEmail.isEmpty { return "Enter your email." }
        if !Self.looksLikeEmail(trimmedEmail) { return "That doesn't look like an email address." }
        return nil
    }

    var passwordIssue: String? {
        guard hasAttemptedSubmit else { return nil }
        return password.isEmpty ? "Enter your password." : nil
    }

    /// A light shape check (something@something.tld). The server is the
    /// real judge; this just catches typos before a round trip.
    nonisolated static func looksLikeEmail(_ value: String) -> Bool {
        value.wholeMatch(of: /[^@\s]+@[^@\s]+\.[^@\s]+/) != nil
    }

    /// Editing either field clears a failure from the last attempt, so an
    /// old message never sits next to new input.
    func fieldsChanged() {
        errorMessage = nil
    }

    // MARK: Sign in

    /// Returns true when signed in, so the view can dismiss.
    func signInWithEmail() async -> Bool {
        hasAttemptedSubmit = true
        guard emailIssue == nil, passwordIssue == nil, !isBusy else {
            Haptics.error()
            return false
        }
        return await run(.email) {
            try await self.client.signIn(email: self.trimmedEmail, password: self.password)
        }
    }

    func signIn(with provider: SocialProvider, using authenticate: WebAuthenticate) async -> Bool {
        guard !isBusy else { return false }
        return await run(.social(provider)) {
            let state = UUID().uuidString
            let callback = try await authenticate(
                self.client.socialSignInURL(for: provider, state: state), AuthClient.callbackScheme
            )
            return try AuthClient.token(fromCallback: callback, provider: provider, expectedState: state)
        }
    }

    /// Fills in Apple's request: name and email (Apple shares them only the
    /// first time), and a fresh nonce.
    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.makeNonce()
        appleNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func signInWithApple(_ result: Result<ASAuthorization, Error>) async -> Bool {
        guard !isBusy else { return false }
        let nonce = appleNonce
        appleNonce = nil
        switch result {
        case .failure(let error):
            // Closing Apple's sheet isn't a failure.
            if (error as? ASAuthorizationError)?.code == .canceled { return false }
            errorMessage = AuthError.appleFailed.errorDescription
            Haptics.error()
            return false
        case .success(let authorization):
            return await run(.apple) {
                guard let nonce,
                      let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                      let tokenData = credential.identityToken,
                      let token = String(data: tokenData, encoding: .utf8)
                else { throw AuthError.appleFailed }
                return try await self.client.signIn(appleIdentityToken: token, nonce: nonce)
            }
        }
    }

    nonisolated static func makeNonce() -> String {
        var generator = SystemRandomNumberGenerator()
        return (0..<32).map { _ in String(format: "%02x", UInt8.random(in: .min ... .max, using: &generator)) }.joined()
    }

    nonisolated static func sha256(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func run(_ method: Method, token: () async throws -> String) async -> Bool {
        inProgress = method
        errorMessage = nil
        defer { inProgress = nil }
        do {
            try await session.signIn(token: try await token())
            Haptics.success()
            return true
        } catch is CancellationError {
            return false
        } catch ASWebAuthenticationSessionError.canceledLogin {
            // Closing the browser sheet isn't a failure.
            return false
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't sign in. Try again."
            Haptics.error()
            return false
        }
    }
}
