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
    /// Set by the first run while its account page is showing: that page
    /// says signing in takes what was made here along, so it's uploaded
    /// without asking a second time.
    var uploadsWithoutAsking = false

    private let authClient: AuthClient = {
        #if DEBUG
        if UITestMode.isActive { return UITestMode.authClient() }
        #endif
        return AuthClient()
    }()
    static let ownerKey = "localStore.account.ownerID"

    /// Signed out: everything stays on this iPhone. Channel numbers come
    /// from sample data, since there's no channel to read.
    static let deviceAPI = CachedCreatorAPI(store: .device, remote: nil, passthrough: MockCreatorAPI.shared)

    private init() {
        #if DEBUG
        // UI tests start from a clean slate, before any store opens.
        UITestMode.prepareIfRequested()
        #endif
        DeviceData.seedIfNeeded(LocalStore.device)
        #if PERF_SEED
        PerfSeed.seedIfNeeded(LocalStore.device)
        #endif
        let hasToken = TokenStore.read() != nil
        isSignedIn = hasToken
        api = Self.deviceAPI
        if hasToken {
            api = makeAccountAPI()
            // Signed in from an earlier launch: keep the name, photo and
            // YouTube connection current (they change on the web).
            Task { await refreshProfile() }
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
        if uploadsWithoutAsking {
            uploadsWithoutAsking = false
            uploadOffer = nil
            DeviceData.upload(from: .device, to: .account)
        } else {
            uploadOffer = DeviceData.summary(of: .device)
        }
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
        let me = try? await authClient.me(token: token)
        let user = me?.user
        let owner = user?.id
        if let previousOwner, previousOwner != owner {
            LocalStore.account.wipe()
            TakeLibrary.account.wipe()
            InsightProgressLog.log(for: .account).wipe()
            AskHistory.history(for: .account).wipe()
            await ScriptVersionStore.account.deleteAll()
        }
        if let me {
            LocalStore.account.setProfile(me.profile)
        }
        if let owner {
            defaults.set(owner, forKey: Self.ownerKey)
        } else {
            defaults.removeObject(forKey: Self.ownerKey)
        }
    }

    /// The signed-in account's name, email, photo and YouTube connection,
    /// as last read from GET /me. Nil when signed out.
    var profile: AccountProfile? {
        isSignedIn ? LocalStore.account.profile : nil
    }

    /// Re-reads GET /me: at launch and whenever the app comes back to the
    /// front (say, from connecting YouTube in Safari), so Settings and Home
    /// update without a restart. Left as it is when offline; a 401 signs
    /// out, like any other request.
    func refreshProfile() async {
        guard isSignedIn, let token = TokenStore.read() else { return }
        do {
            let me = try await authClient.me(token: token)
            guard isSignedIn, TokenStore.read() == token,
                  UserDefaults.standard.string(forKey: Self.ownerKey) == me.user.id else { return }
            LocalStore.account.setProfile(me.profile)
        } catch AuthError.sessionExpired {
            handleUnauthorized(rejectedToken: token)
        } catch {
            // Offline or a server hiccup: keep what's shown.
        }
    }

    /// Signed out only: deletes everything on this iPhone's own store (what
    /// the creator made, takes, script versions, insight progress, questions
    /// asked) and puts the sample data back, as on first launch. The account
    /// isn't touched.
    func deleteDeviceData() async {
        guard !isSignedIn else { return }
        DeviceData.reset(.device)
        TakeLibrary.device.wipe()
        InsightProgressLog.log(for: .device).wipe()
        AskHistory.history(for: .device).wipe()
        await ScriptVersionStore.device.deleteAll()
        await Reminders.shared.reschedule(using: api)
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
            AskHistory.history(for: .account).wipe()
            Task { await ScriptVersionStore.account.deleteAll() }
            UserDefaults.standard.removeObject(forKey: Self.ownerKey)
        }
    }

    private func makeAccountAPI() -> CachedCreatorAPI {
        #if DEBUG
        if UITestMode.startsSignedIn { return UITestMode.accountAPI() }
        #endif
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
