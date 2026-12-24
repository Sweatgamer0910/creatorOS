//
//  IdeaBoardTests.swift
//  CreatorOSTests
//
//  The Ideas tab (prompt 54): each idea's stage, search over titles, notes
//  and series, the filters and sorts, series sections with their
//  progress, episodes in order, and a pasted link kept out of the title.
//

import Foundation
import Testing
@testable import CreatorOS

private let base = Date(timeIntervalSince1970: 1_800_000_000)

private func idea(
    _ id: String, _ title: String, notes: String? = nil, series: String? = nil,
    episode: Int? = nil, daysAgo: Double = 0
) -> Idea {
    let date = base.addingTimeInterval(-daysAgo * 86_400)
    return Idea(id: id, title: title, notes: notes, seriesId: series, episodeNumber: episode, createdAt: date, updatedAt: date)
}

private func card(_ id: String, idea: String, _ status: PipelineStatus) -> ContentItem {
    ContentItem(id: id, title: id, status: status, dueDate: nil, ideaId: idea, scriptId: nil)
}

private let challenges = Series(id: "se1", title: "30-Day Challenges", description: nil, cadence: nil)
private let builds = Series(id: "se2", title: "Studio Builds", description: nil, cadence: nil)

/// Three unfiled ideas and a series of four, at different stages.
private func board() -> IdeaBoard {
    IdeaBoard(
        ideas: [
            idea("a", "Studio tour on a $0 budget", notes: "Borrowed lights\nSecond line", daysAgo: 1),
            idea("b", "Café lighting tricks", daysAgo: 3),
            idea("c", "Why I quit the gym", notes: "A story about habits", daysAgo: 0),
            idea("e1", "Day one", series: "se1", episode: 1, daysAgo: 10),
            idea("e3", "Day thirty", series: "se1", episode: 3, daysAgo: 8),
            idea("e2", "Day fifteen", series: "se1", episode: 2, daysAgo: 9),
            idea("ex", "Bonus episode", series: "se1", daysAgo: 7),
        ],
        series: [builds, challenges],
        cards: [
            card("k1", idea: "e1", .published),
            card("k2", idea: "e2", .editing),
            card("k3", idea: "a", .scripted),
        ],
        rooms: []
    )
}

private func ids(_ sections: [IdeaBoard.Section]) -> [String] {
    sections.flatMap { $0.items.map(\.id) }
}

@Suite("Ideas: stage")
struct IdeaStageTests {

    @Test func theCardSaysWhereTheVideoIs() {
        let items = Dictionary(uniqueKeysWithValues: board().items.map { ($0.id, $0.stage) })
        #expect(items["e1"] == .published)
        #expect(items["a"] == .scripted)
        #expect(items["b"] == .idea)
    }

    @Test func withoutACardTheRoomSays() {
        let room = VideoRoom(
            id: "r1", title: "x", stage: .filming, ideaID: "b", scriptID: nil, contentItemID: nil,
            brief: "", titleOptions: [], shotList: [], createdAt: base, updatedAt: base
        )
        #expect(IdeaBoard.stage(of: "b", cards: [], rooms: [room]) == .filming)
        #expect(IdeaBoard.stage(of: "z", cards: [], rooms: [room]) == .idea)
    }

    @Test func rowsShowOneLineOfNotesAndTheEpisode() {
        let items = Dictionary(uniqueKeysWithValues: board().items.map { ($0.id, $0) })
        #expect(items["a"]?.notesLine == "Borrowed lights")
        #expect(items["e3"]?.seriesLabel == "30-Day Challenges · Ep 3")
        #expect(items["ex"]?.seriesLabel == "30-Day Challenges")
        #expect(items["b"]?.seriesLabel == nil)
    }
}

@Suite("Ideas: search")
struct IdeaSearchTests {

    @Test func titles() {
        #expect(ids(board().sections(matching: "studio tour")) == ["a"])
    }

    @Test func notes() {
        #expect(ids(board().sections(matching: "habits")) == ["c"])
    }

    @Test func seriesNames() {
        #expect(Set(ids(board().sections(matching: "challenges"))) == ["e1", "e2", "e3", "ex"])
    }

    @Test func caseAndAccentsDontMatter() {
        #expect(ids(board().sections(matching: "CAFE")) == ["b"])
    }

    @Test func blankSearchShowsEverything() {
        #expect(ids(board().sections(matching: "   ")).count == 7)
    }

    @Test func noMatchShowsNothing() {
        #expect(board().sections(matching: "zebra").isEmpty)
    }
}

@Suite("Ideas: filters and sort")
struct IdeaFilterTests {

    @Test func notStartedIsStillAnIdea() {
        #expect(Set(ids(board().sections(progress: .notStarted))) == ["b", "c", "e3", "ex"])
    }

    @Test func inProgressIsStartedButNotOut() {
        // Scripted and editing; published isn't in progress.
        #expect(Set(ids(board().sections(progress: .inProgress))) == ["a", "e2"])
    }

    @Test func oneSeries() {
        #expect(Set(ids(board().sections(series: .series("se1")))) == ["e1", "e2", "e3", "ex"])
        #expect(board().sections(series: .series("se2")).isEmpty)
    }

    @Test func notInASeries() {
        #expect(Set(ids(board().sections(series: .none))) == ["a", "b", "c"])
    }

    @Test func filtersCombineWithSearch() {
        #expect(ids(board().sections(matching: "thirty", progress: .notStarted, series: .series("se1"))) == ["e3"])
        // "Day" also matches the series name, so the bonus episode is in.
        #expect(ids(board().sections(matching: "day", progress: .notStarted, series: .series("se1"))) == ["ex", "e3"])
    }

    @Test func newestFirst() {
        #expect(board().sections(sortedBy: .newest).first?.items.map(\.id) == ["c", "a", "b"])
    }

    @Test func byTitle() {
        #expect(board().sections(sortedBy: .title).first?.items.map(\.id) == ["b", "a", "c"])
    }
}

@Suite("Ideas: series")
struct IdeaSeriesTests {

    @Test func unfiledFirstThenEachSeriesByTitle() {
        let sections = board().sections()
        #expect(sections.map { $0.series?.id } == [nil, "se1"])
        // A series with no ideas shows no section.
        #expect(!sections.contains { $0.series?.id == "se2" })
    }

    @Test func progressCountsPublishedEpisodes() {
        let progress = board().progress(of: "se1")
        #expect(progress.published == 1)
        #expect(progress.total == 4)
        #expect(progress.label == "1 of 4 published")
    }

    @Test func progressCountsTheWholeSeriesEvenWhenFiltered() {
        let section = board().sections(matching: "thirty").first { $0.series != nil }
        #expect(section?.items.map(\.id) == ["e3"])
        #expect(section?.progress?.label == "1 of 4 published")
    }

    @Test func anEmptySeriesHasNothingPublished() {
        #expect(board().progress(of: "se2").label == "0 of 0 published")
    }

    @Test func episodesInOrderThenUnnumbered() {
        #expect(board().episodes(of: "se1").map(\.id) == ["e1", "e2", "e3", "ex"])
    }
}

@Suite("Ideas: capture")
struct CaptureTextTests {

    @Test func plainTextIsTheTitle() {
        #expect(CaptureText.split("Studio tour") == .init(title: "Studio tour", link: nil))
    }

    @Test func aPastedLinkIsNeverTheTitle() {
        let parts = CaptureText.split("https://www.youtube.com/watch?v=abc123")
        #expect(parts.title == "")
        #expect(parts.link?.absoluteString == "https://www.youtube.com/watch?v=abc123")
    }

    @Test func wordsAroundALinkStayTheTitle() {
        let parts = CaptureText.split("Great lighting idea - https://youtu.be/xyz for later")
        #expect(parts.title == "Great lighting idea for later")
        #expect(parts.link?.host() == "youtu.be")
    }

    @Test func onlyWebLinks() {
        #expect(CaptureText.split("Email me at a@b.com").link == nil)
    }

    @Test func aSpaceAfterALinkFinishesIt() {
        #expect(CaptureText.isLinkFinished("https://youtu.be/xyz "))
        #expect(!CaptureText.isLinkFinished("https://youtu.be/xy"))
        #expect(!CaptureText.isLinkFinished("Just words "))
    }

    @Test func theChipShowsTheSite() {
        #expect(CaptureText.label(for: URL(string: "https://www.youtube.com/watch?v=1")!) == "youtube.com")
    }
}

@Suite("Ideas: capture saves")
@MainActor
struct IdeaCaptureTests {

    @Test func returnSavesAndClearsTheField() async {
        let model = IdeaLabModel(api: MockCreatorAPI(latency: .zero, ideas: []))
        await model.load()
        model.draftTitle = "One take, no edits"
        #expect(await model.capture())
        #expect(model.ideas.first?.title == "One take, no edits")
        #expect(model.draftTitle.isEmpty)
    }

    @Test func aPastedLinkBecomesTheRoomsResearchNote() async throws {
        let api = MockCreatorAPI(latency: .zero, ideas: [])
        let model = IdeaLabModel(api: api)
        await model.load()
        model.draftTitle = "https://www.youtube.com/watch?v=abc"
        model.takeLink()
        #expect(model.draftTitle.isEmpty)
        #expect(model.draftLink != nil)
        // No title yet: nothing saved.
        #expect(await model.capture() == false)
        model.draftTitle = "Copy this lighting"
        #expect(await model.capture())
        #expect(model.ideas.first?.title == "Copy this lighting")
        #expect(model.draftLink == nil)
        // The room is made in the background.
        var room: VideoRoom?
        for _ in 0..<100 {
            room = try await api.listRooms().first { $0.ideaID == model.ideas.first?.id }
            if room != nil { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(room?.researchNotes.first?.link?.absoluteString == "https://www.youtube.com/watch?v=abc")
    }

    @Test func aLinkBeingTypedIsTakenWholeOnceTheFieldHoldsStill() async throws {
        let model = IdeaLabModel(api: MockCreatorAPI(latency: .zero, ideas: []))
        model.draftTitle = "https://yout"
        model.draftChanged()
        // Still typing: nothing taken yet, and nothing cut off.
        #expect(model.draftLink == nil)
        model.draftTitle = "https://youtu.be/xyz"
        model.draftChanged()
        #expect(model.draftLink == nil)
        try await Task.sleep(for: CaptureText.settle * 3)
        #expect(model.draftLink?.absoluteString == "https://youtu.be/xyz")
        #expect(model.draftTitle.isEmpty)
    }

    @Test func movingToASeriesMakesItTheNextEpisode() async throws {
        let model = IdeaLabModel(api: MockCreatorAPI(latency: .zero))
        await model.load()
        let loose = try #require(model.ideas.first { $0.seriesId == nil })
        let seriesID = try #require(model.series.first?.id)
        let expected = model.nextEpisode(in: seriesID, excluding: loose.id)
        await model.move(loose, toSeries: seriesID)
        let moved = try #require(model.ideas.first { $0.id == loose.id })
        #expect(moved.seriesId == seriesID)
        #expect(moved.episodeNumber == expected)
        await model.move(moved, toSeries: nil)
        #expect(model.ideas.first { $0.id == loose.id }?.seriesId == nil)
    }
}
