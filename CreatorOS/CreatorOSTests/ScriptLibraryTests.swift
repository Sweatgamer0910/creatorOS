//
//  ScriptLibraryTests.swift
//  CreatorOSTests
//
//  The Scripts library: grouping (Writing, Ready, Filmed), which card a
//  script belongs to, sorting, search with the matching line, the export
//  text, and deleting a script while its room and card stay.
//

import Foundation
import Testing
@testable import CreatorOS

private func script(
    _ id: String, title: String = "A script", hook: String = "", intro: String = "", body: String = "", outro: String = "",
    complete: Set<ScriptSection> = [], ideaId: String? = nil, edited: Int = 0
) -> Script {
    Script(
        id: id, title: title, hook: hook, intro: intro, body: body, outro: outro,
        hookComplete: complete.contains(.hook), introComplete: complete.contains(.intro),
        bodyComplete: complete.contains(.body), outroComplete: complete.contains(.outro),
        ideaId: ideaId, updatedAt: TestClock.days(edited)
    )
}

private func card(_ id: String, _ status: PipelineStatus, script: String? = nil, idea: String? = nil, due: Int? = nil) -> ContentItem {
    ContentItem(id: id, title: id, status: status, dueDate: due.map { TestClock.days($0) }, ideaId: idea, scriptId: script)
}

@Suite("Script library: groups")
struct ScriptLibraryGroupTests {

    @Test func nothingWrittenIsStillWriting() {
        #expect(ScriptLibrary.group(for: script("s"), card: nil) == .writing)
    }

    @Test func readyWhenEveryWrittenSectionIsComplete() {
        // Intro and outro are empty, so they don't hold it back.
        let done = script("s", hook: "Hook", body: "Body", complete: [.hook, .body])
        #expect(ScriptLibrary.group(for: done, card: nil) == .ready)

        let notYet = script("s", hook: "Hook", body: "Body", complete: [.hook])
        #expect(ScriptLibrary.group(for: notYet, card: nil) == .writing)
    }

    @Test func whitespaceIsntWriting() {
        let blankBody = script("s", hook: "Hook", body: "  \n ", complete: [.hook])
        #expect(ScriptLibrary.group(for: blankBody, card: nil) == .ready)
    }

    @Test func filmedOnlyOnceTheCardIsPastFilming() {
        let writing = script("s", hook: "Hook")
        #expect(ScriptLibrary.group(for: writing, card: card("c", .filming)) == .writing)
        #expect(ScriptLibrary.group(for: writing, card: card("c", .editing)) == .filmed)
        #expect(ScriptLibrary.group(for: writing, card: card("c", .published)) == .filmed)
    }

    @Test func emptyGroupsAreHiddenAndOrderIsFixed() {
        let library = ScriptLibrary(
            scripts: [script("a", hook: "x"), script("b", hook: "x")],
            cards: [card("c", .published, script: "b")], rooms: []
        )
        let groups = library.sections(sortedBy: .lastEdited).map(\.group)
        #expect(groups == [.writing, .filmed])
    }

    @Test func theCardComesFromTheScriptItsRoomOrItsIdea() {
        let rooms = [VideoRoom(
            id: "r", title: "R", stage: .editing, ideaID: nil, scriptID: "viaRoom", contentItemID: "c2",
            brief: "", titleOptions: [], shotList: [], createdAt: .now, updatedAt: .now
        )]
        let cards = [card("c1", .filming, script: "direct"), card("c2", .editing), card("c3", .published, idea: "i")]
        let library = ScriptLibrary(
            scripts: [script("direct"), script("viaRoom"), script("viaIdea", ideaId: "i"), script("none")],
            cards: cards, rooms: rooms
        )
        let stages = Dictionary(uniqueKeysWithValues: library.items.map { ($0.id, $0.card?.id) })
        #expect(stages["direct"] == "c1")
        #expect(stages["viaRoom"] == "c2")
        #expect(stages["viaIdea"] == "c3")
        #expect(stages["none"] == .some(nil))
        // Without a card a script shows at Scripted.
        #expect(library.items.first { $0.id == "none" }?.stage == .scripted)
    }
}

@Suite("Script library: sorting")
struct ScriptLibrarySortTests {

    private let library = ScriptLibrary(
        scripts: [
            script("a", title: "banana", edited: -3),
            script("b", title: "Apple", edited: -1),
            script("c", title: "cherry", edited: -2),
            script("d", title: "date", edited: 0),
        ],
        cards: [card("ca", .idea, script: "a", due: 5), card("cc", .idea, script: "c", due: 2)],
        rooms: []
    )

    private func order(_ sort: ScriptLibrary.Sort) -> [String] {
        library.sections(sortedBy: sort).flatMap(\.items).map(\.id)
    }

    @Test func lastEditedIsNewestFirst() {
        #expect(order(.lastEdited) == ["d", "b", "c", "a"])
    }

    @Test func titleIgnoresCase() {
        #expect(order(.title) == ["b", "a", "c", "d"])
    }

    @Test func dueDateIsSoonestFirstThenUndatedByEdit() {
        #expect(order(.dueDate) == ["c", "a", "d", "b"])
    }

    @Test func everySortHasAStableName() {
        // The choice is remembered by its raw value.
        #expect(ScriptLibrary.Sort.allCases.map(\.rawValue) == ["lastEdited", "dueDate", "title"])
    }
}

@Suite("Script library: search")
struct ScriptLibrarySearchTests {

    private let library = ScriptLibrary(
        scripts: [
            script("title", title: "Studio tour on a budget", hook: "Nothing here"),
            script("body", title: "Daily uploads", body: "First line.\nThe café light was perfect.\nLast line."),
            script("outro", title: "Edit on a phone", outro: "Subscribe for the next one"),
        ],
        cards: [], rooms: []
    )

    private func ids(_ query: String) -> Set<String> {
        Set(library.sections(sortedBy: .lastEdited, matching: query).flatMap(\.items).map(\.id))
    }

    @Test func searchesTitlesAndAllFourSections() {
        #expect(ids("studio") == ["title"])
        #expect(ids("light") == ["body"])
        #expect(ids("subscribe") == ["outro"])
        #expect(ids("on a") == ["title", "outro"])
    }

    @Test func caseAndAccentsDontMatter() {
        #expect(ids("CAFE") == ["body"])
        #expect(ids("Café") == ["body"])
    }

    @Test func aBlankQueryShowsEverythingAndNoMatchShowsNothing() {
        #expect(ids("   ") == ["title", "body", "outro"])
        #expect(ids("zebra").isEmpty)
    }

    @Test func theMatchingLineIsShownWithItsSection() {
        let match = library.match(for: "body", query: "cafe")
        #expect(match?.section == .body)
        #expect(match?.excerpt == "The café light was perfect.")
    }

    @Test func aTitleMatchNeedsNoLine() {
        let match = library.match(for: "title", query: "tour")
        #expect(match == ScriptLibrary.Match(section: nil, excerpt: nil))
        #expect(library.match(for: "title", query: "") == nil)
    }

    @Test func aLongLineIsShortenedAroundTheMatch() {
        let line = String(repeating: "word ", count: 40) + "needle " + String(repeating: "more ", count: 40)
        let excerpt = ScriptLibrary.excerpt(line, around: "needle", width: 60)
        #expect(excerpt.contains("needle"))
        #expect(excerpt.hasPrefix("…") && excerpt.hasSuffix("…"))
        #expect(excerpt.count <= 62)
        // A short line is left whole.
        #expect(ScriptLibrary.excerpt("A short line", around: "short") == "A short line")
    }

    @Test func theHookPreviewIsItsFirstLineWithWords() {
        #expect(ScriptLibrary.firstLine(of: "\n  \n  Day 30.  \nMore") == "Day 30.")
        #expect(ScriptLibrary.firstLine(of: "   ") == nil)
    }

    /// 150 scripts the size PERF_SEED makes: a keystroke (filter, group,
    /// sort and the matching lines for a screenful) stays well inside a frame.
    @Test func searchingOneHundredFiftyLongScriptsIsInstant() {
        let paragraph = "Week one felt easy. Week two the ideas ran dry, so I started filming whatever was in front of me. "
        let scripts = (0..<150).map { index in
            script(
                "p\(index)", title: "Script \(index): a long video about consistency",
                hook: paragraph, intro: paragraph, body: String(repeating: paragraph + "\n", count: 20), outro: paragraph,
                complete: index.isMultiple(of: 2) ? [.hook, .intro] : [.hook], edited: -index
            )
        }
        let library = ScriptLibrary(scripts: scripts, cards: [], rooms: [])
        let clock = ContinuousClock()
        var worst = Duration.zero
        for query in ["w", "we", "wee", "week", "front of me", "zebra", "consistency", "Script 14"] {
            let elapsed = clock.measure {
                let sections = library.sections(sortedBy: .lastEdited, matching: query)
                for item in sections.flatMap(\.items).prefix(12) {
                    _ = library.match(for: item.id, query: query)
                }
            }
            worst = max(worst, elapsed)
        }
        // Debug build, Simulator: generous, and still under a 60 Hz frame.
        #expect(worst < .milliseconds(16), "Worst keystroke took \(worst)")
    }
}

@Suite("Script library: export")
struct ScriptExportTests {

    private let sample = script(
        "s", title: "  Thirty days  ", hook: "Day 30.", intro: "", body: "Week one.\n\nWeek two.", outro: "Bye.",
        complete: [.hook]
    )

    @Test func plainTextIsTheTitleAndWrittenSectionsOnly() {
        #expect(ScriptExport.plainText(sample) == """
        Thirty days

        Hook

        Day 30.

        Body

        Week one.

        Week two.

        Outro

        Bye.

        """)
    }

    @Test func markdownUsesHeadings() {
        #expect(ScriptExport.markdown(sample) == """
        # Thirty days

        ## Hook

        Day 30.

        ## Body

        Week one.

        Week two.

        ## Outro

        Bye.

        """)
    }

    @Test func nothingElseGoesOut() {
        let text = ScriptExport.plainText(sample) + ScriptExport.markdown(sample)
        for extra in ["read", "complete", "CreatorOS", "Intro"] {
            #expect(!text.contains(extra))
        }
    }

    @Test func anEmptyScriptIsJustItsTitle() {
        #expect(ScriptExport.plainText(script("e", title: " ")) == "Untitled Script\n")
        #expect(ScriptExport.markdown(script("e", title: "Plan")) == "# Plan\n")
    }

    @Test func fileNamesDropCharactersFilesCantHave() {
        #expect(ScriptExport.fileName(script("f", title: "A/B: test?"), extension: "md") == "A-B- test-.md")
    }
}

@MainActor
@Suite("Script library: delete and duplicate")
struct ScriptDeleteTests {

    @Test func theMockKeepsTheRoomAndCard() async throws {
        let api = MockCreatorAPI(latency: .zero)
        try await api.deleteScript(id: "s1")
        #expect(try await api.listScripts().contains { $0.id == "s1" } == false)
        let card = try await api.listPipeline().first { $0.id == "c1" }
        #expect(card != nil && card?.scriptId == nil && card?.ideaId == "i1")
        let room = try await api.listRooms().first { $0.id == "r1" }
        #expect(room != nil && room?.scriptID == nil)
        await #expect(throws: CreatorAPIError.notFound) { try await api.deleteScript(id: "s1") }
    }

    @Test func anOfflineDeleteWaitsThenUnlinksAndDeletes() async throws {
        let server = SwitchableRemote()
        let store = LocalStore(owner: .account, location: .inMemory)
        let api = CachedCreatorAPI(store: store, remote: server, passthrough: server)
        _ = try await api.listScripts()
        _ = try await api.listPipeline()
        _ = try await api.listRooms()
        await server.setOnline(false)

        try await api.deleteScript(id: "s1")
        #expect(try await api.listScripts().contains { $0.id == "s1" } == false)
        #expect(store.isPending(.script, id: "s1"))
        // Here, straight away: the card and room stay, without the link.
        let card = try await api.listPipeline().first { $0.id == "c1" }
        #expect(card?.scriptId == nil && card?.status == .filming)
        #expect(try await api.listRooms().first { $0.id == "r1" }?.scriptID == nil)

        await server.setOnline(true)
        await api.sync()

        #expect(server.log.all.contains("deleteScript"))
        #expect(try await server.base.listScripts().contains { $0.id == "s1" } == false)
        #expect(try await server.base.listPipeline().first { $0.id == "c1" }?.status == .filming)
        #expect(try await server.base.listRooms().contains { $0.id == "r1" })
        #expect(store.pendingRecords().isEmpty)
    }

    @Test func aScriptMadeOfflineAndDeletedSendsNothing() async throws {
        let server = SwitchableRemote()
        let store = LocalStore(owner: .account, location: .inMemory)
        let api = CachedCreatorAPI(store: store, remote: server, passthrough: server)
        _ = try await api.listScripts()
        await server.setOnline(false)

        let made = try await api.createScript(title: "Never mind", ideaID: nil)
        try await api.deleteScript(id: made.id)
        #expect(store.pendingRecords().isEmpty)
    }

    @Test func duplicateCopiesTheTextWithoutTheIdea() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let model = ScriptStudioModel(api: api)
        await model.load()
        let original = try #require(model.scripts.first { $0.id == "s1" })

        await model.duplicate(original)

        let copy = try #require(model.scripts.first { $0.title == "\(original.title) (Copy)" })
        #expect(copy.id != original.id)
        #expect(copy.hook == original.hook && copy.body == original.body && copy.outro == original.outro)
        #expect(copy.hookComplete == original.hookComplete && copy.bodyComplete == original.bodyComplete)
        #expect(copy.ideaId == nil)
        #expect(model.errorMessage == nil)
    }

    @Test func deleteFromTheLibraryRemovesOnlyTheScript() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let model = ScriptStudioModel(api: api)
        await model.load()
        let doomed = try #require(model.scripts.first { $0.id == "s2" })

        await model.delete(doomed)

        #expect(model.script(id: "s2") == nil)
        #expect(model.library.items.contains { $0.id == "s2" } == false)
        #expect(model.cards.contains { $0.id == "c3" })
    }
}

@Suite("Script library: live delete")
struct LiveScriptDeleteTests {

    @Test func deleteScriptSendsDeleteAndAcceptsA204() async throws {
        let server = StubServer(["DELETE /api/v1/scripts/s1": .json(204, "")])
        try await server.api().deleteScript(id: "s1")
        #expect(server.requests.first?.method == "DELETE")
        #expect(server.requests.map(\.path) == ["/api/v1/scripts/s1"])
    }
}
