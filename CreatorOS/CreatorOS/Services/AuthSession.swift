//
//  AuthSession.swift
//  CreatorOS
//
//  Whether native screens talk to the real account, and which local store
//  they read:
//
//  - Signed out: the device store (LocalStore.device), kept on this iPhone
//    across launches. Nothing leaves the phone.
//  - Signed in: the account store (LocalStore.account), a cache of the
//    account that syncs with /api/v1 (CachedCreatorAPI).
//
//  Signing in checks who the token belongs to; if the cached account data
//  is someone else's, it's wiped first. Then, if the creator made anything
//  while signed out, `uploadOffer` asks whether to upload it.
//
//  Signing out and deleting the account wipe the account store. A 401 (the
//  session expired) does not: edits waiting to sync are kept for when the
//  same person signs back in.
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
    /// What the creator made while signed out, offered for upload right
    /// after they sign in. Nil once they've answered.
    var uploadOffer: DeviceData.Summary?

    private let authClient = AuthClient()
    private static let ownerKey = "localStore.account.ownerID"

    /// Signed out: everything stays on this iPhone. Channel numbers come
    /// from sample data, since there's no channel to read.
    static let deviceAPI = CachedCreatorAPI(store: .device, remote: nil, passthrough: MockCreatorAPI.shared)

    private init() {
        DeviceData.seedIfNeeded(LocalStore.device)
        #if PERF_SEED
        PerfSeed.seedIfNeeded(LocalStore.device)
        #endif
        let hasToken = TokenStore.read() != nil
        isSignedIn = hasToken
        api = Self.deviceAPI
        if hasToken {
            api = makeAccountAPI()
            // Signed in from an earlier launch: keep the greeting's name
            // current (it can change on the web).
            Task { await refreshName() }
        }
    }

    /// The local store behind `api`.
    var store: LocalStore { (api as? CachedCreatorAPI)?.store ?? .device }

    func signIn(token: String) async throws {
        try TokenStore.save(token)
        await claimAccountStore(token: token)
        sessionExpired = false
        isSignedIn = true
        api = makeAccountAPI()
        uploadOffer = DeviceData.summary(of: .device)
        Task { await syncNow() }
    }

    /// Ends the session on the server too, forgets the token and wipes the
    /// account's data from this iPhone. Signed out locally even if the
    /// server can't be reached.
    func signOut() async {
        // Last chance for queued edits to reach the account before the
        // local copy goes.
        await syncNow()
        if let token = TokenStore.read() {
            await authClient.signOut(token: token)
        }
        endSession(wipingAccountData: true)
    }

    /// Permanently deletes the CreatorOS account, then signs out and wipes
    /// its data from this iPhone. Throws (and stays signed in) if the
    /// server didn't confirm the deletion.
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
        endSession(wipingAccountData: true)
    }

    /// Called by LiveCreatorAPI on a 401. Only signs out if the rejected
    /// token is still the saved one, so a slow request that fails after a
    /// fresh sign-in can't throw the new token away. The account store is
    /// kept, so unsynced edits survive until the creator signs back in.
    func handleUnauthorized(rejectedToken: String) {
        guard isSignedIn, TokenStore.read() == rejectedToken else { return }
        endSession(wipingAccountData: false)
        sessionExpired = true
    }

    // MARK: Sync and upload

    /// Pulls and pushes now (back online, app active). Signed out, nothing.
    func syncNow() async {
        await (api as? CachedCreatorAPI)?.sync()
    }

    /// Moves what the creator made while signed out into their account.
    func acceptUpload() {
        uploadOffer = nil
        guard isSignedIn else { return }
        DeviceData.upload(from: .device, to: .account)
        Task { await syncNow() }
    }

    /// Leaves it on this iPhone; it's there again after signing out.
    func declineUpload() {
        uploadOffer = nil
    }

    // MARK: Private

    /// Makes sure the account store holds this person's data: if it was
    /// someone else's (or can't be confirmed), it's wiped before use.
    private func claimAccountStore(token: String) async {
        let defaults = UserDefaults.standard
        let previousOwner = defaults.string(forKey: Self.ownerKey)
        let user = try? await authClient.currentUser(token: token)
        let owner = user?.id
        if let previousOwner, previousOwner != owner {
            LocalStore.account.wipe()
            TakeLibrary.account.wipe()
            InsightProgressLog.log(for: .account).wipe()
            await ScriptVersionStore.account.deleteAll()
        }
        if let user {
            LocalStore.account.setDisplayName(user.name)
        }
        if let owner {
            defaults.set(owner, forKey: Self.ownerKey)
        } else {
            defaults.removeObject(forKey: Self.ownerKey)
        }
    }

    /// Re-reads the name for Home's greeting. Left as it is when offline;
    /// a rejected token is handled by the data requests (LiveCreatorAPI).
    private func refreshName() async {
        guard let token = TokenStore.read(),
              let user = try? await authClient.currentUser(token: token),
              isSignedIn, TokenStore.read() == token,
              UserDefaults.standard.string(forKey: Self.ownerKey) == user.id else { return }
        LocalStore.account.setDisplayName(user.name)
    }

    private func endSession(wipingAccountData: Bool) {
        TokenStore.delete()
        isSignedIn = false
        api = Self.deviceAPI
        uploadOffer = nil
        if wipingAccountData {
            LocalStore.account.wipe()
            TakeLibrary.account.wipe()
            InsightProgressLog.log(for: .account).wipe()
            Task { await ScriptVersionStore.account.deleteAll() }
            UserDefaults.standard.removeObject(forKey: Self.ownerKey)
        }
    }

    private func makeAccountAPI() -> CachedCreatorAPI {
        let live = LiveCreatorAPI(
            baseURL: AppConfig.apiBaseURL,
            token: { TokenStore.read() },
            onUnauthorized: { rejected in
                await AuthSession.shared.handleUnauthorized(rejectedToken: rejected)
            }
        )
        return CachedCreatorAPI(store: .account, remote: live, passthrough: live)
    }
}
