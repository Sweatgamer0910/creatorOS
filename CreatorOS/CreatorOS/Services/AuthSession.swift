//
//  AuthSession.swift
//  CreatorOS
//
//  Whether native screens talk to the real account. With a bearer token in
//  the Keychain, `api` is LiveCreatorAPI; without one it's MockCreatorAPI
//  (sample data), exactly as before.
//
//  A 401 from the server means the token is dead: it's deleted, the session
//  flips to signed out, and `sessionExpired` asks the UI to say so once.
//
//  The sign-in screen (Features/SignIn) gets a token from AuthClient and
//  hands it to `signIn(token:)`. Settings calls `signOut()` and
//  `deleteAccount()`.
//

import Foundation

@Observable
@MainActor
final class AuthSession {

    static let shared = AuthSession()

    private(set) var isSignedIn: Bool
    /// The data client for the current state. Native screens rebuild their
    /// models when this changes (see ContentView).
    private(set) var api: any CreatorAPI
    /// True after the server rejected the token, until the user has seen it.
    var sessionExpired = false

    private let authClient = AuthClient()

    private init() {
        let hasToken = TokenStore.read() != nil
        isSignedIn = hasToken
        api = MockCreatorAPI.shared
        if hasToken {
            api = makeLiveAPI()
        }
    }

    func signIn(token: String) throws {
        try TokenStore.save(token)
        sessionExpired = false
        isSignedIn = true
        api = makeLiveAPI()
    }

    /// Ends the session on the server too, then forgets the token. The app
    /// is signed out locally even if the server can't be reached.
    func signOut() async {
        if let token = TokenStore.read() {
            await authClient.signOut(token: token)
        }
        endSession()
    }

    /// Permanently deletes the CreatorOS account, then signs out. Throws
    /// (and stays signed in) if the server didn't confirm the deletion.
    func deleteAccount() async throws {
        guard let token = TokenStore.read() else {
            throw AuthError.sessionExpired
        }
        do {
            try await authClient.deleteAccount(token: token)
        } catch AuthError.sessionExpired {
            handleUnauthorized(rejectedToken: token)
            throw AuthError.sessionExpired
        }
        endSession()
    }

    /// Called by LiveCreatorAPI on a 401. Only signs out if the rejected
    /// token is still the saved one, so a slow request that fails after a
    /// fresh sign-in can't throw the new token away.
    func handleUnauthorized(rejectedToken: String) {
        guard isSignedIn, TokenStore.read() == rejectedToken else { return }
        endSession()
        sessionExpired = true
    }

    private func endSession() {
        TokenStore.delete()
        isSignedIn = false
        api = MockCreatorAPI.shared
    }

    private func makeLiveAPI() -> LiveCreatorAPI {
        LiveCreatorAPI(
            baseURL: AppConfig.apiBaseURL,
            token: { TokenStore.read() },
            onUnauthorized: { rejected in
                await AuthSession.shared.handleUnauthorized(rejectedToken: rejected)
            }
        )
    }
}
