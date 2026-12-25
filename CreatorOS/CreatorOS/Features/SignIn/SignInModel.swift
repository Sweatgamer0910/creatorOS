//
//  SignInModel.swift
//  CreatorOS
//
//  Email and password validation, and the two ways to get a bearer token:
//  Better Auth's email sign-in, or Google or Discord through
//  ASWebAuthenticationSession.
//  Either way the token goes to AuthSession, which keeps it in the Keychain.
//

import AuthenticationServices
import Foundation

@Observable
@MainActor
final class SignInModel {

    enum Method: Equatable {
        case email
        case social(SocialProvider)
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
