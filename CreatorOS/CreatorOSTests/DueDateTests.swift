//
//  DueDateTests.swift
//  CreatorOSTests
//
//  Due dates: the chosen day stored at noon in the creator's time zone
//  (and still that day across a daylight-saving change), the quick
//  choices, clearing sent as an explicit null, and the offline queue
//  sending status and due date together.
//

import Foundation
import Testing
@testable import CreatorOS

@Suite("Due dates: the noon rule")
struct DueDateNoonTests {

    /// A time zone with daylight saving, so the change days are real.
    static let newYork: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 2
        return calendar
    }()

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        newYork.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    // 2026-03-08: clocks go forward. 2026-11-01: clocks go back.
    @Test(arguments: [
        (2026, 3, 8, 0, 30), (2026, 3, 8, 23, 59), (2026, 11, 1, 1, 30), (2026, 11, 1, 23, 0), (2026, 12, 22, 9, 0),
    ])
    func theChosenDayIsStoredAtNoonThatDay(year: Int, month: Int, day: Int, hour: Int, minute: Int) {
        let picked = Self.date(year, month, day, hour, minute)
        let stored = DueDate.storedDate(forDay: picked, calendar: Self.newYork)

        #expect(Self.newYork.isDate(stored, inSameDayAs: picked))
        #expect(Self.newYork.component(.hour, from: stored) == 12)
        #expect(Self.newYork.component(.minute, from: stored) == 0)
    }

    @Test func noonSurvivesTheClockChangingBetweenDays() {
        // Stored the day before clocks go forward, read the day after: the
        // gap is 47 hours, but it's still two calendar days.
        let before = DueDate.storedDate(forDay: Self.date(2026, 3, 7), calendar: Self.newYork)
        let after = DueDate.storedDate(forDay: Self.date(2026, 3, 9), calendar: Self.newYork)
        #expect(after.timeIntervalSince(before) == 47 * 3600)
        #expect(Self.newYork.dateComponents([.day], from: before, to: after).day == 2)
    }

    @Test func noonKeepsTheDayInANearbyTimeZone() {
        // Saved in New York, read in Los Angeles or Chicago: same day.
        let stored = DueDate.storedDate(forDay: Self.date(2026, 11, 1), calendar: Self.newYork)
        for identifier in ["America/Los_Angeles", "America/Chicago", "Europe/London"] {
            var other = Calendar(identifier: .gregorian)
            other.timeZone = TimeZone(identifier: identifier)!
            #expect(other.component(.day, from: stored) == 1, "in \(identifier)")
        }
    }

    @Test func tomorrowAcrossTheSpringChange() {
        let now = Self.date(2026, 3, 7, 22)
        let tomorrow = DueDate.QuickChoice.tomorrow.day(from: now, calendar: Self.newYork)
        #expect(tomorrow == DueDate.storedDate(forDay: Self.date(2026, 3, 8), calendar: Self.newYork))
    }

    @Test func thisWeekendIsTheComingSaturdayOrToday() {
        let wednesday = Self.date(2026, 12, 23, 10)
        let sunday = Self.date(2026, 12, 27, 10)
        #expect(DueDate.QuickChoice.thisWeekend.day(from: wednesday, calendar: Self.newYork)
            == DueDate.storedDate(forDay: Self.date(2026, 12, 26), calendar: Self.newYork))
        #expect(DueDate.QuickChoice.thisWeekend.day(from: sunday, calendar: Self.newYork)
            == DueDate.storedDate(forDay: sunday, calendar: Self.newYork))
    }

    @Test(arguments: [1, 2])
    func nextWeekIsTheMondayAfterTheWeekend(firstWeekday: Int) {
        // Whether the region starts weeks on Sunday (1) or Monday (2),
        // Next Week is Monday the 28th, never Sunday the 27th.
        var calendar = Self.newYork
        calendar.firstWeekday = firstWeekday
        let monday = DueDate.storedDate(forDay: Self.date(2026, 12, 28), calendar: calendar)
        for now in [Self.date(2026, 12, 23, 10), Self.date(2026, 12, 26, 10), Self.date(2026, 12, 27, 10)] {
            #expect(DueDate.QuickChoice.nextWeek.day(from: now, calendar: calendar) == monday, "from \(now)")
        }
    }

    @Test func theReminderFiresAt9OnTheStoredDay() throws {
        let due = DueDate.storedDate(forDay: Self.date(2026, 11, 1), calendar: Self.newYork)
        let item = ContentItem(id: "c1", title: "Fall back", status: .filming, dueDate: due)
        let plans = Reminders.plans(for: [item], now: Self.date(2026, 10, 30), calendar: Self.newYork)

        let fire = try #require(plans.first?.fireDate)
        #expect(fire.day == 1)
        #expect(fire.month == 11)
        #expect(fire.hour == Reminders.reminderHour)
    }
}

// MARK: - What the app sends

@Suite("Due dates: requests")
struct DueDateRequestTests {

    /// Clearing must send `"dueDate": null`: leaving the key out would keep
    /// the old date on the server.
    @Test func clearingSendsAnExplicitNull() async throws {
        let server = StubServer(["PATCH /api/v1/pipeline/c1": .json(200, ContractFixtures.item)])
        _ = try await server.api().setDueDate(id: "c1", to: nil)

        let body = try #require(server.requests.first?.bodyObject)
        #expect(body.keys.sorted() == ["dueDate"])
        #expect(body["dueDate"] is NSNull)
        let raw = try #require(server.requests.first?.body.flatMap { String(data: $0, encoding: .utf8) })
        #expect(raw.contains("\"dueDate\":null"))
    }

    @Test func settingSendsAnISODateWithAnOffset() async throws {
        let server = StubServer(["PATCH /api/v1/pipeline/c1": .json(200, ContractFixtures.item)])
        let noon = DueDate.storedDate(forDay: DueDateNoonTests.date(2026, 12, 23), calendar: DueDateNoonTests.newYork)
        _ = try await server.api().setDueDate(id: "c1", to: noon)

        let body = try #require(server.requests.first?.bodyObject)
        #expect(body.keys.sorted() == ["dueDate"])
        // Noon in New York is 17:00 UTC in winter.
        #expect(body["dueDate"] as? String == "2026-12-23T17:00:00.000Z")
    }

    @Test func theQueuedUpdateSendsStatusAndDueDateTogether() async throws {
        let server = StubServer(["PATCH /api/v1/pipeline/c1": .json(200, ContractFixtures.item)])
        _ = try await server.api().updateContentItem(id: "c1", status: .editing, dueDate: nil)

        #expect(server.requests.count == 1)
        let body = try #require(server.requests.first?.bodyObject)
        #expect(body.keys.sorted() == ["dueDate", "status"])
        #expect(body["status"] as? String == "editing")
        #expect(body["dueDate"] is NSNull)
    }
}

// MARK: - Offline

@MainActor
@Suite struct DueDateSyncTests {

    let server = SwitchableRemote()
    let store = LocalStore(owner: .account, location: .inMemory)

    func makeAPI() -> CachedCreatorAPI {
        CachedCreatorAPI(store: store, remote: server, passthrough: server)
    }

    @Test func aDateSetOfflineSyncsWithTheStatusInOneRequest() async throws {
        let api = makeAPI()
        _ = try await api.listPipeline()
        await server.setOnline(false)
        let card = try #require(try await api.listPipeline().first)
        let noon = DueDate.storedDate(forDay: .now.addingTimeInterval(3 * 86_400))

        _ = try await api.setDueDate(id: card.id, to: noon)
        _ = try await api.moveContentItem(id: card.id, to: .editing)
        #expect(store.isPending(.contentItem, id: card.id))
        #expect(try await api.listPipeline().first { $0.id == card.id }?.dueDate == noon)

        await server.setOnline(true)
        await api.sync()

        #expect(server.log.all.filter { $0 == "updateContentItem" }.count == 1)
        let onServer = try #require(try await server.base.listPipeline().first { $0.id == card.id })
        #expect(onServer.dueDate == noon)
        #expect(onServer.status == .editing)
        #expect(store.pendingRecords().isEmpty)
    }

    @Test func clearingOfflineClearsOnTheServer() async throws {
        let api = makeAPI()
        let card = try #require(try await api.listPipeline().first { $0.dueDate != nil })
        await server.setOnline(false)

        _ = try await api.setDueDate(id: card.id, to: nil)
        await server.setOnline(true)
        await api.sync()

        let onServer = try #require(try await server.base.listPipeline().first { $0.id == card.id })
        #expect(onServer.dueDate == nil)
        #expect(onServer.status == card.status)
    }

    @Test func aCardMadeOfflineKeepsItsDateWhenItSyncs() async throws {
        let api = makeAPI()
        _ = try await api.listPipeline()
        await server.setOnline(false)
        let card = try await api.createContentItem(title: "Dated offline", ideaID: nil, scriptID: nil)
        let noon = DueDate.storedDate(forDay: .now.addingTimeInterval(86_400))
        _ = try await api.setDueDate(id: card.id, to: noon)

        await server.setOnline(true)
        await api.sync()

        let onServer = try #require(try await server.base.listPipeline().first { $0.title == "Dated offline" })
        #expect(onServer.dueDate == noon)
        #expect(server.log.all == ["createContentItem", "updateContentItem"])
    }

    @Test func homeAndTheWidgetReadTheNewDate() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let card = try #require(try await api.listPipeline().first { $0.status != .published })
        // Older than any sample date, so it's the one due soonest.
        let soonest = DueDate.storedDate(forDay: .now.addingTimeInterval(-400 * 86_400))

        _ = try await api.setDueDate(id: card.id, to: soonest)
        let pipeline = try await api.listPipeline()

        // Overdue comes first, for Home's Next Up and the widget alike.
        #expect(ProducerSchedule.nextVideo(in: pipeline)?.id == card.id)
        let snapshot = WidgetSync.snapshot(
            pipeline: pipeline, rooms: [], scripts: [], ideas: [], pin: nil, target: 3,
            takeCount: { _ in 0 }, source: .device
        )
        #expect(snapshot.video?.dueDate == soonest)
    }
}
