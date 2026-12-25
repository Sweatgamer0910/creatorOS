//
//  FirstRunTests.swift
//  CreatorOSTests
//
//  The first minute (prompt 58): its pages and Skip (everything skipped in
//  two taps), the typed idea saved for real and leading Home, that idea
//  surviving signing in, the interview offered as a Home row, and
//  sign-in's errors clearing as the person types.
//

import Foundation
import Testing
@testable import CreatorOS

private func freshDefaults() -> UserDefaults {
    let name = "FirstRunTests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

private func idea(_ id: String, updatedDaysAgo days: Int = 0) -> Idea {
    Idea(id: id, title: "Idea \(id)", createdAt: TestClock.days(-days), updatedAt: TestClock.days(-days))
}

private func card(_ id: String, due days: Int?, ideaId: String? = nil, status: PipelineStatus = .scripted) -> ContentItem {
    ContentItem(id: id, title: "Card \(id)", status: status, dueDate: days.map { TestClock.days($0) }, ideaId: ideaId, scriptId: nil)
}

@Suite("First run: pages and Skip")
struct FirstRunStepTests {

    @Test func youTubeIsOnlyThereSignedIn() {
        #expect(FirstRun.Step.steps(isSignedIn: false) == [.idea, .account])
        #expect(FirstRun.Step.steps(isSignedIn: true) == [.idea, .account, .channel])
        #expect(FirstRun.Step.idea.next(isSignedIn: false) == .account)
        // Without an account, the account page is the last.
        #expect(FirstRun.Step.account.next(isSignedIn: false) == nil)
        #expect(FirstRun.Step.account.next(isSignedIn: true) == .channel)
        #expect(FirstRun.Step.channel.next(isSignedIn: true) == nil)
        #expect(FirstRun.Step.account.position(isSignedIn: false) == "Step 2 of 2")
        #expect(FirstRun.Step.channel.position(isSignedIn: true) == "Step 3 of 3")
    }

    @Test func skippingEverythingIsTwoTaps() {
        // Skip on the idea, then Skip (or Continue Without an Account).
        let first = FirstRun.afterSkipping(.idea)
        #expect(first == .account)
        #expect(FirstRun.afterSkipping(.account) == nil)
        #expect(FirstRun.afterSkipping(.channel) == nil)
    }

    @Test func showsOnceAndNotToPeopleAlreadySignedIn() {
        #expect(FirstRun.shouldShow(hasCompleted: false, isSignedIn: false))
        #expect(!FirstRun.shouldShow(hasCompleted: true, isSignedIn: false))
        #expect(!FirstRun.shouldShow(hasCompleted: false, isSignedIn: true))
    }
}

@MainActor
@Suite("First run: the idea leads Home")
struct FirstRunHeroTests {

    private func videos(ideas: [Idea], pipeline: [ContentItem] = [], rooms: [VideoRoom] = []) -> [NextStep.Video] {
        NextStep.videos(pipeline: pipeline, rooms: rooms, scripts: [], ideas: ideas)
    }

    @Test func thePinnedIdeaBeatsADatedVideo() {
        let all = videos(ideas: [idea("first")], pipeline: [card("c1", due: 2)])
        // Without a pin, the dated card leads.
        #expect(FirstRun.hero(in: all, pin: nil, now: TestClock.now)?.id == "c1")
        let pin = FirstRun.HeroPin(ideaID: "first", pinnedAt: TestClock.now)
        #expect(FirstRun.hero(in: all, pin: pin, now: TestClock.now)?.ideaID == "first")
    }

    @Test func anOverdueVideoStillWins() {
        let all = videos(ideas: [idea("first")], pipeline: [card("late", due: -1)])
        let pin = FirstRun.HeroPin(ideaID: "first", pinnedAt: TestClock.now)
        #expect(FirstRun.hero(in: all, pin: pin, now: TestClock.now)?.id == "late")
    }

    @Test func thePinLastsAWeek() {
        let all = videos(ideas: [idea("first")], pipeline: [card("c1", due: 9)])
        let pin = FirstRun.HeroPin(ideaID: "first", pinnedAt: TestClock.now)
        #expect(FirstRun.hero(in: all, pin: pin, now: TestClock.days(6))?.ideaID == "first")
        #expect(FirstRun.hero(in: all, pin: pin, now: TestClock.days(8))?.id == "c1")
    }

    @Test func thePinFollowsTheIdeaIntoTheRoomAndCard() {
        // The idea got a card and a room; the video is the card now.
        let room = makeRoom(id: "r1", stage: .scripted, ideaID: "first", contentItemID: "c-first")
        let all = videos(
            ideas: [idea("first")],
            pipeline: [card("c-first", due: nil, ideaId: "first"), card("c2", due: 3)],
            rooms: [room]
        )
        let pin = FirstRun.HeroPin(ideaID: "first", pinnedAt: TestClock.now)
        #expect(FirstRun.hero(in: all, pin: pin, now: TestClock.now)?.id == "c-first")
    }

    @Test func aPublishedOrDeletedIdeaLetsHomePickAsUsual() {
        let pin = FirstRun.HeroPin(ideaID: "first", pinnedAt: TestClock.now)
        let gone = videos(ideas: [], pipeline: [card("c1", due: 2)])
        #expect(FirstRun.hero(in: gone, pin: pin, now: TestClock.now)?.id == "c1")
        let published = videos(ideas: [idea("first")], pipeline: [card("p", due: nil, ideaId: "first", status: .published), card("c1", due: 2)])
        #expect(FirstRun.hero(in: published, pin: pin, now: TestClock.now)?.id == "c1")
    }

    @Test func continueSavesARealIdeaAndPinsIt() async throws {
        let pins = FirstRun.PinStore(defaults: freshDefaults())
        let model = FirstRunModel(pins: pins)
        #expect(!model.canSave)
        model.title = "   "
        #expect(!model.canSave)
        model.title = "  I tried every budget mic  "

        let api = MockCreatorAPI(latency: .zero)
        let saved = try #require(await model.save(using: api, now: TestClock.now))
        #expect(saved.title == "I tried every budget mic")
        #expect(try await api.listIdeas().contains { $0.id == saved.id })
        #expect(pins.pin == FirstRun.HeroPin(ideaID: saved.id, pinnedAt: TestClock.now))
        // Saved once: Continue now moves on instead of saving again.
        #expect(!model.canSave)
    }
}

@MainActor
@Suite("First run: the idea survives signing in")
struct FirstRunSignInTests {

    @Test func anIdeaTypedSignedOutIsTheHeroAfterSigningIn() async throws {
        let pins = FirstRun.PinStore(defaults: freshDefaults())

        // Signed out: the device store, with the samples.
        let device = LocalStore(owner: .device, location: .inMemory)
        DeviceData.seed(device)
        let deviceAPI = CachedCreatorAPI(store: device, remote: nil, passthrough: MockCreatorAPI(latency: .zero))
        let model = FirstRunModel(pins: pins)
        model.title = "Shot on a phone"
        let typed = try #require(await model.save(using: deviceAPI))
        #expect(typed.id.hasPrefix("local-"))

        // Signing in from the first run uploads without asking (what
        // AuthSession does with `uploadsWithoutAsking`).
        let account = LocalStore(owner: .account, location: .inMemory)
        DeviceData.upload(from: device, to: account)
        let server = SwitchableRemote()
        let accountAPI = CachedCreatorAPI(store: account, remote: server, passthrough: server)
        await accountAPI.sync()

        // On the server, under the server's id.
        let onServer = try #require(try await server.base.listIdeas().first { $0.title == "Shot on a phone" })
        #expect(onServer.id != typed.id)

        // Home, signed in: the idea leads, and the pin follows the new id.
        let home = HomeModel(api: accountAPI, pins: pins)
        await home.load()
        #expect(home.hero?.title == "Shot on a phone")
        #expect(pins.pin?.ideaID == onServer.id)
    }
}

@MainActor
@Suite("First run: the interview is a row on Home")
struct InterviewOfferTests {

    @Test func offeredUntilMemoryHasTheCreatorsOwnNotes() {
        // Signed out, memory holds only samples: still offered.
        #expect(InterviewOffer.shouldOffer(memory: SampleData.channelMemory, isDeclined: false))
        #expect(InterviewOffer.shouldOffer(memory: [], isDeclined: false))
        let own = ChannelMemoryEntry(
            id: "mine", category: .voice, text: "Calm, no hype.", source: .you, createdAt: TestClock.now
        )
        #expect(!InterviewOffer.shouldOffer(memory: SampleData.channelMemory + [own], isDeclined: false))
        // "Not Now" is final; the interview stays in Settings.
        #expect(!InterviewOffer.shouldOffer(memory: [], isDeclined: true))
    }

    @Test func homeOffersItOnlyOnceMemoryIsRead() async {
        let home = HomeModel(api: MockCreatorAPI(latency: .zero), pins: FirstRun.PinStore(defaults: freshDefaults()))
        #expect(!home.offersInterview(isDeclined: false))
        await home.load()
        // The mock's memory is the samples.
        #expect(home.offersInterview(isDeclined: false))
        #expect(!home.offersInterview(isDeclined: true))
    }
}

@MainActor
@Suite("First run: sign-in errors")
struct SignInErrorTests {

    @Test func editingClearsTheLastFailure() {
        let model = SignInModel()
        model.errorMessage = "That email and password don't match a CreatorOS account."
        model.fieldsChanged()
        #expect(model.errorMessage == nil)
    }
}
