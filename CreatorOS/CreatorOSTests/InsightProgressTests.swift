//
//  InsightProgressTests.swift
//  CreatorOSTests
//
//  Progress on Growth's advice: Trying, Done or Not for Me, with dates,
//  kept on this iPhone per owner.
//

import Foundation
import Testing
@testable import CreatorOS

@MainActor
@Suite("Growth: progress")
struct InsightProgressTests {

    let defaults: UserDefaults
    let advice = CoachInsight(id: "recommendation-consistency", type: .recommendation, confidence: .medium, message: "Upload steadily.")
    let other = CoachInsight(id: "recommendation-momentum", type: .recommendation, confidence: .medium, message: "Keep the style.")

    init() {
        let suite = "InsightProgressTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    @Test func markingRecordsTheStatusAndDate() {
        let log = InsightProgressLog(owner: .account, defaults: defaults)
        log.mark(advice, as: .trying, now: TestClock.now)

        #expect(log.status(of: advice.id) == .trying)
        #expect(log.marked == [advice.id])
        #expect(log.entries[advice.id]?.since == TestClock.now)
    }

    @Test func theSameStatusAgainChangesNothing() {
        let log = InsightProgressLog(owner: .account, defaults: defaults)
        log.mark(advice, as: .trying, now: TestClock.now)
        log.mark(advice, as: .trying, now: TestClock.days(3))

        #expect(log.entries[advice.id]?.markedAt == TestClock.now)
    }

    @Test func aNewStatusKeepsWhenItWasFirstMarked() {
        let log = InsightProgressLog(owner: .account, defaults: defaults)
        log.mark(advice, as: .trying, now: TestClock.now)
        log.mark(advice, as: .done, now: TestClock.days(5))

        let entry = log.entries[advice.id]
        #expect(entry?.status == .done)
        #expect(entry?.since == TestClock.now)
        #expect(entry?.markedAt == TestClock.days(5))
    }

    @Test func clearingPutsItBackInTryNext() {
        let log = InsightProgressLog(owner: .account, defaults: defaults)
        log.mark(advice, as: .notForMe)
        log.clear(advice.id)

        #expect(log.status(of: advice.id) == nil)
        #expect(GrowthAdvice.tryNext([advice], marked: log.marked).map(\.id) == [advice.id])
    }

    @Test func triedListsTheMostRecentFirst() {
        let log = InsightProgressLog(owner: .account, defaults: defaults)
        log.mark(advice, as: .trying, now: TestClock.days(-4))
        log.mark(other, as: .done, now: TestClock.days(-1))

        #expect(log.tried.map(\.id) == [other.id, advice.id])
    }

    @Test func itSurvivesARelaunch() {
        InsightProgressLog(owner: .account, defaults: defaults).mark(advice, as: .done, now: TestClock.now)
        let reopened = InsightProgressLog(owner: .account, defaults: defaults)

        #expect(reopened.status(of: advice.id) == .done)
        // The snapshot keeps the message for What You've Tried.
        #expect(reopened.entries[advice.id]?.insight.message == advice.message)
    }

    @Test func eachOwnerHasItsOwnLog() {
        InsightProgressLog(owner: .account, defaults: defaults).mark(advice, as: .done)
        #expect(InsightProgressLog(owner: .device, defaults: defaults).entries.isEmpty)
    }

    @Test func signingOutWipesTheAccountsLog() {
        let log = InsightProgressLog(owner: .account, defaults: defaults)
        log.mark(advice, as: .trying)
        log.wipe()

        #expect(log.entries.isEmpty)
        #expect(InsightProgressLog(owner: .account, defaults: defaults).entries.isEmpty)
    }

    @Test func entriesSayTheirDate() {
        let log = InsightProgressLog(owner: .account, defaults: defaults)
        log.mark(advice, as: .trying, now: TestClock.now)
        let day = TestClock.now.formatted(.dateTime.month(.abbreviated).day())

        #expect(log.entries[advice.id]?.dateLine == "Trying since \(day)")
        log.mark(advice, as: .done, now: TestClock.now)
        #expect(log.entries[advice.id]?.dateLine == "Done \(day)")
    }

    @Test func tappingTheCurrentStatusAgainUnmarks() {
        let model = CoachModel(api: MockCreatorAPI(latency: .zero), progress: InsightProgressLog(owner: .account, defaults: defaults))
        model.mark(advice, as: .trying)
        #expect(model.progress.status(of: advice.id) == .trying)
        model.mark(advice, as: .trying)
        #expect(model.progress.status(of: advice.id) == nil)
    }

    @Test func compareNeedsAVideo() async {
        let decline = CoachInsight(id: "hypothesis-decline-reason", type: .hypothesis, confidence: .exploratory, message: "Maybe.")
        let model = CoachModel(api: MockCreatorAPI(latency: .zero, hasChannel: false), progress: InsightProgressLog(owner: .account, defaults: defaults))
        await model.load()

        #expect(model.videos.isEmpty)
        #expect(model.step(for: decline) == nil)
        #expect(model.step(for: advice) == .setNextDueDate)
    }
}
