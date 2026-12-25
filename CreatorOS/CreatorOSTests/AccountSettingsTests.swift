//
//  AccountSettingsTests.swift
//  CreatorOSTests
//
//  Settings (prompt 57): sign-in, GET /me with the profile and YouTube
//  connection, a 401 that signs out, sign-out's wipe forgetting the
//  profile, deleting this iPhone's data (which leaves nothing to offer for
//  upload), and the reminder time with its preview.
//

import Foundation
import Testing
@testable import CreatorOS

/// An AuthClient pointed at a stub server, with no real network.
private func client(_ server: StubServer) -> AuthClient {
    let configuration = LiveCreatorAPI.defaultConfiguration()
    configuration.protocolClasses = [StubURLProtocol.self]
    return AuthClient(siteURL: URL(string: "https://\(server.host)")!, configuration: configuration)
}

@Suite("Settings: sign-in and the account")
struct AccountClientTests {

    @Test func signInReturnsTheSessionToken() async throws {
        let server = StubServer(["POST /api/auth/sign-in/email": .json(200, #"{"token":"t-123","user":{"id":"u1"}}"#)])
        let token = try await client(server).signIn(email: "sam@example.com", password: "secret")
        #expect(token == "t-123")
        #expect(server.requests.first?.bodyObject?["email"] as? String == "sam@example.com")
    }

    @Test func wrongPasswordSaysSo() async {
        let server = StubServer(["POST /api/auth/sign-in/email": .json(401, #"{"code":"INVALID_EMAIL_OR_PASSWORD"}"#)])
        await #expect(throws: AuthError.invalidCredentials) {
            _ = try await client(server).signIn(email: "sam@example.com", password: "nope")
        }
    }

    @Test func meReadsTheProfileAndTheYouTubeConnection() async throws {
        let server = StubServer(["GET /api/v1/me": .json(200, """
            {"user":{"id":"u1","name":"Sam Rivera","email":"sam@example.com","image":"https://example.com/sam.jpg"},
             "workspace":{"id":"w1"},"youtubeConnected":true,"extra":1}
            """)])
        let me = try await client(server).me(token: "tok")
        #expect(server.requests.first?.authorization == "Bearer tok")
        #expect(me.user.id == "u1")
        let profile = me.profile
        #expect(profile.name == "Sam Rivera")
        #expect(profile.email == "sam@example.com")
        #expect(profile.imageURL?.absoluteString == "https://example.com/sam.jpg")
        #expect(profile.youtubeConnected == true)
        #expect(profile.initials == "SR")
    }

    @Test func aMissingFieldIsUnknownNotFalse() async throws {
        let server = StubServer(["GET /api/v1/me": .json(200, #"{"user":{"id":"u1","name":null}}"#)])
        let profile = try await client(server).me(token: "tok").profile
        #expect(profile.youtubeConnected == nil)
        #expect(profile.name == nil)
        #expect(profile.imageURL == nil)
        #expect(profile.initials == "")
    }

    @Test func onlyAnHTTPSPhotoIsLoaded() async throws {
        let server = StubServer(["GET /api/v1/me": .json(200, #"{"user":{"id":"u1","email":"sam@example.com","image":"http://example.com/a.jpg"}}"#)])
        let profile = try await client(server).me(token: "tok").profile
        #expect(profile.imageURL == nil)
        #expect(profile.initials == "S")
    }

    @Test func a401FromMeIsAnEndedSession() async {
        // AuthSession.refreshProfile signs out on this, like any other 401.
        let server = StubServer(["GET /api/v1/me": .json(401, #"{"error":"Unauthorized"}"#)])
        await #expect(throws: AuthError.sessionExpired) {
            _ = try await client(server).me(token: "old")
        }
    }

    @Test func deletingTheAccountSendsDelete() async throws {
        let server = StubServer(["DELETE /api/v1/account": .json(200, "{}")])
        try await client(server).deleteAccount(token: "tok")
        #expect(server.requests.map(\.method) == ["DELETE"])
    }
}

@MainActor
@Suite("Settings: what's kept on this iPhone")
struct AccountStoreTests {

    @Test func theProfileIsKeptWithTheStoreAndSigningOutForgetsIt() {
        let store = LocalStore(owner: .account, location: .inMemory)
        store.setProfile(AccountProfile(name: "Sam Rivera", email: "sam@example.com", youtubeConnected: false))
        #expect(store.profile?.email == "sam@example.com")
        // Home's greeting reads the same name.
        #expect(store.displayName == "Sam Rivera")

        // Signing out wipes the account store.
        store.wipe()
        #expect(store.profile == nil)
        #expect(store.displayName == nil)
    }

    @Test func deletingThisiPhonesDataLeavesOnlySamplesAndNothingToUpload() async throws {
        let device = LocalStore(owner: .device, location: .inMemory)
        DeviceData.seed(device)
        let api = CachedCreatorAPI(store: device, remote: nil, passthrough: MockCreatorAPI(latency: .zero))
        _ = try await api.createIdea(NewIdea(title: "Made signed out"))
        #expect(DeviceData.summary(of: device)?.ideas == 1)

        DeviceData.reset(device)

        // Nothing of the creator's is left, so signing in offers no upload.
        #expect(DeviceData.summary(of: device) == nil)
        #expect(device.values(.idea, as: Idea.self).contains { $0.title == "Made signed out" } == false)
        // The samples are back, as on first launch.
        #expect(device.value(.idea, id: "i1", as: Idea.self) != nil)
    }
}

@MainActor
@Suite("Settings: reminder time")
struct ReminderTimeTests {

    private func card(_ id: String, dueInDays days: Int) -> ContentItem {
        ContentItem(id: id, title: "Video \(id)", status: .scripted, dueDate: TestClock.days(days), ideaId: nil, scriptId: nil)
    }

    @Test func theDefaultIsNineAM() {
        #expect(Reminders.Time.standard == Reminders.Time(hour: 9, minute: 0))
        #expect(Reminders.Time(minutes: 540) == .standard)
        // Out of range falls back to 9 AM.
        #expect(Reminders.Time(minutes: -5) == .standard)
        #expect(Reminders.Time(minutes: 24 * 60) == .standard)
        #expect(Reminders.Time(minutes: 18 * 60 + 30) == Reminders.Time(hour: 18, minute: 30))
    }

    @Test func remindersComeAtTheChosenTime() throws {
        let plans = Reminders.plans(for: [card("a", dueInDays: 2)], at: Reminders.Time(hour: 18, minute: 30), now: TestClock.now)
        let fire = try #require(plans.first?.fireDate)
        #expect(fire.hour == 18)
        #expect(fire.minute == 30)
    }

    @Test func aLaterTimeTodayStillCounts() {
        // Noon now; a reminder due today at 6:30 PM is still ahead, at
        // 9 AM it has passed.
        let today = [card("t", dueInDays: 0)]
        #expect(Reminders.plans(for: today, at: Reminders.Time(hour: 18, minute: 30), now: TestClock.now).count == 1)
        #expect(Reminders.plans(for: today, now: TestClock.now).isEmpty)
    }

    @Test func thePreviewIsTheSoonestThree() {
        let items = [card("d", dueInDays: 9), card("a", dueInDays: 1), card("c", dueInDays: 5), card("b", dueInDays: 3)]
        let next = Reminders.plans(for: items, now: TestClock.now).prefix(3)
        #expect(next.map(\.id) == ["a", "b", "c"].map { Reminders.identifierPrefix + $0 })
    }
}
