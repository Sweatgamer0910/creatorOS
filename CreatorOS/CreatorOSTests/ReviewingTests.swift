//
//  ReviewingTests.swift
//  CreatorOSTests
//
//  Reviewing proposals (prompt 53): one amber thing on the script page,
//  where drafts go, the deck's paging, nothing changing the script before
//  Accept, and Undo for a few seconds after every decision.
//

import Foundation
import Testing
@testable import CreatorOS

private func draft(_ id: String, _ section: ScriptSection, note: Bool = false, hook: Bool = false) -> ScriptReview.WriterDraft {
    ScriptReview.WriterDraft(id: id, section: section, isNote: note, isHookOption: hook)
}

@Suite("Reviewing: one amber button")
struct ScriptReviewAmberTests {

    @Test func pageOrderIsSectionBySection() {
        let rule = UUID()
        let pending = ScriptReview.pending(
            writer: [draft("b1", .body), draft("h1", .hook, hook: true), draft("h2", .hook, hook: true), draft("o1", .outro)],
            rules: [ScriptReview.RuleDraft(id: rule, section: .hook)]
        )
        #expect(pending == [.hooks, .rule(rule), .writer("b1"), .writer("o1")])
    }

    @Test func hooksShareOneDeck() {
        let pending = ScriptReview.pending(writer: (1...3).map { draft("h\($0)", .hook, hook: true) }, rules: [])
        #expect(pending == [.hooks])
    }

    @Test func notesNeverTakeTheAmber() {
        let pending = ScriptReview.pending(writer: [draft("n", .hook, note: true), draft("b", .body)], rules: [])
        #expect(pending == [.writer("b")])
        #expect(ScriptReview.amber(pending: ScriptReview.pending(writer: [draft("n", .hook, note: true)], rules: []), hasNextStep: false) == nil)
    }

    @Test func theFirstWaitingDraftHasIt() {
        let pending = ScriptReview.pending(writer: [draft("i", .intro), draft("b", .body)], rules: [])
        #expect(ScriptReview.amber(pending: pending, hasNextStep: true) == .draft(.writer("i")))
    }

    @Test func theNextStepHasItOnlyWhenNothingWaits() {
        #expect(ScriptReview.amber(pending: [], hasNextStep: true) == .nextStep)
        #expect(ScriptReview.amber(pending: [], hasNextStep: false) == nil)
    }
}

@Suite("Reviewing: where a draft goes")
struct ScriptReviewPlacementTests {

    @Test func eachDraftSaysWhatAcceptDoes() {
        #expect(ScriptReview.placement(for: .nextBeat(.body)) == "Adds to the end of the body")
        #expect(ScriptReview.placement(for: .alternateHooks) == "Replaces your hook")
        #expect(ScriptReview.placement(for: .matchStyle(.intro, examples: [])) == "Replaces the whole intro")
        #expect(ScriptReview.placement(for: .tighten(.body, paragraph: "Short one.")) == "Replaces \u{201C}Short one.\u{201D}")
        #expect(ScriptReview.placement(for: .pacingNote(.body)) == nil)
        #expect(ScriptReview.placement(for: .payoffNote) == nil)
    }

    @Test func longPassagesAreClipped() {
        let clipped = ScriptReview.clip(String(repeating: "word ", count: 40), limit: 20)
        #expect(clipped.hasSuffix("…"))
        #expect(clipped.count <= 21)
        #expect(ScriptReview.clip("Two\nlines") == "Two lines")
    }

    @Test func undoOnlyWhenTheTextIsUntouched() {
        let applied = ScriptReview.Applied(section: .body, before: "Mine.", after: "Mine.\n\nTheirs.")
        #expect(ScriptReview.undo(applied, current: "Mine.\n\nTheirs.") == "Mine.")
        #expect(ScriptReview.undo(applied, current: "Mine.\n\nTheirs, edited.") == nil)
    }
}

@Suite("Reviewing: the deck")
struct DeckPagingTests {

    @Test func countsFromOne() {
        #expect(DeckPaging.counter(1, of: 5) == "2 of 5")
    }

    @Test func keepsTheChosenPage() {
        #expect(DeckPaging.index(of: "c", in: ["a", "b", "c"], lastIndex: 0) == 2)
    }

    @Test func theNextTakesThePlaceOfOneThatLeft() {
        // "b" was on show at index 1 and was used or skipped.
        #expect(DeckPaging.index(of: "b", in: ["a", "c"], lastIndex: 1) == 1)
        // The last one left: show the new last.
        #expect(DeckPaging.index(of: "c", in: ["a", "b"], lastIndex: 2) == 1)
        #expect(DeckPaging.index(of: "a", in: [String](), lastIndex: 0) == nil)
    }
}

@Suite("Reviewing: the Writer's drafts")
@MainActor
struct WriterReviewTests {

    private func setUp(hook: String = "My hook.", body: String = "My body.") -> (WriterModel, ScriptEditorModel) {
        var script = SampleData.scripts[0]
        script.hook = hook
        script.body = body
        let api = MockCreatorAPI(latency: .zero)
        let editor = ScriptEditorModel(
            script: script, api: api,
            versions: ScriptVersionStore(folder: URL.temporaryDirectory.appending(path: "v-\(UUID().uuidString)")),
            onSaved: { _ in }
        )
        let writer = WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .zero))
        writer.undoWindow = .milliseconds(150)
        return (writer, editor)
    }

    private func run(_ task: WriterTask, on writer: WriterModel) async throws {
        writer.run(task)
        while writer.isBusy { try await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func nothingChangesTheScriptBeforeAccept() async throws {
        let (writer, editor) = setUp()
        let before = editor.draft
        try await run(.nextBeat(.body), on: writer)
        try await run(.alternateHooks, on: writer)
        try await run(.pacingNote(.body), on: writer)
        #expect(writer.pending.count >= 3)
        #expect(editor.draft == before)
    }

    @Test func everyDraftKeepsItsAuthorAndLabel() async throws {
        let (writer, _) = setUp()
        try await run(.nextBeat(.body), on: writer)
        try await run(.alternateHooks, on: writer)
        for proposal in writer.pending {
            #expect(proposal.contribution.author == .writer)
            // A Fact without evidence is never shown as one.
            if proposal.contribution.evidence.isEmpty {
                #expect(proposal.contribution.kind != .fact)
            }
        }
    }

    @Test func acceptThenUndoPutsTheTextBack() async throws {
        let (writer, editor) = setUp()
        try await run(.nextBeat(.body), on: writer)
        let proposal = try #require(writer.pending.first)
        writer.accept(proposal)
        #expect(editor.draft.body != "My body.")
        #expect(writer.recent?.status == .accepted)
        writer.undo()
        #expect(editor.draft.body == "My body.")
        #expect(writer.pending.map(\.id) == [proposal.id])
        #expect(writer.recent == nil)
    }

    @Test func undoWontThrowAwayTypingAfterAccept() async throws {
        let (writer, editor) = setUp()
        try await run(.nextBeat(.body), on: writer)
        writer.accept(try #require(writer.pending.first))
        editor.draft.body += " More of mine."
        writer.undo()
        #expect(editor.draft.body.hasSuffix("More of mine."))
        #expect(writer.errorMessage != nil)
    }

    @Test func aDismissCanBeUndoneForAFewSeconds() async throws {
        let (writer, editor) = setUp()
        try await run(.nextBeat(.body), on: writer)
        let proposal = try #require(writer.pending.first)
        writer.dismiss(proposal)
        #expect(writer.pending.isEmpty)
        writer.undo()
        #expect(writer.pending.map(\.id) == [proposal.id])
        #expect(editor.draft.body == "My body.")
    }

    @Test func aDismissIsFinalOnceTheWindowCloses() async throws {
        let (writer, _) = setUp()
        try await run(.nextBeat(.body), on: writer)
        writer.dismiss(try #require(writer.pending.first))
        try await Task.sleep(for: .milliseconds(400))
        #expect(writer.recent == nil)
        writer.undo()
        #expect(writer.pending.isEmpty)
    }

    @Test func usingOneHookSetsTheOthersAsideAndUndoBringsThemBack() async throws {
        let (writer, editor) = setUp()
        try await run(.alternateHooks, on: writer)
        let options = writer.hookOptions
        try #require(options.count > 1)
        writer.accept(options[1])
        #expect(editor.draft.hook == options[1].contribution.body)
        #expect(writer.hookOptions.isEmpty)
        writer.undo()
        #expect(editor.draft.hook == "My hook.")
        #expect(writer.hookOptions.map(\.id) == options.map(\.id))
    }

    @Test func gotItOnANoteChangesNothing() async throws {
        let (writer, editor) = setUp()
        let before = editor.draft
        try await run(.pacingNote(.body), on: writer)
        writer.accept(try #require(writer.pending.first))
        #expect(editor.draft == before)
        #expect(writer.pending.isEmpty)
    }
}

@Suite("Reviewing: rules rewrites and lessons")
@MainActor
struct OtherReviewUndoTests {

    @Test func aRulesRewriteCanBeUndone() throws {
        let editor = ScriptEditorModel(
            script: SampleData.scripts[0], api: MockCreatorAPI(latency: .zero),
            versions: ScriptVersionStore(folder: URL.temporaryDirectory.appending(path: "v-\(UUID().uuidString)")),
            onSaved: { _ in }
        )
        editor.draft.body = "Intro. I really want to show you this. End."
        let tools = ScriptToolsModel(editor: editor)
        tools.tightenWithRules(.init(section: .body, text: "I really want to show you this."))
        let proposal = try #require(tools.ruleProposals.first)
        tools.accept(proposal)
        #expect(!editor.draft.body.contains("really"))
        tools.undo()
        #expect(editor.draft.body == "Intro. I really want to show you this. End.")
        #expect(tools.ruleProposals.map(\.id) == [proposal.id])
        tools.dismiss(proposal)
        #expect(tools.ruleProposals.isEmpty)
        tools.undo()
        #expect(tools.ruleProposals.map(\.id) == [proposal.id])
    }

    @Test func aSkippedLessonCanBeUndone() {
        let model = VideoAnalysisModel(
            video: SampleData.publishedVideos[1], all: SampleData.publishedVideos,
            api: MockCreatorAPI(latency: .zero), engine: MockTeamEngine(wordDelay: .zero)
        )
        let lesson = AnalystLesson(kind: .pattern, confidence: .medium, evidence: ["Views at day 7: 1,200 vs 900"], text: "Shorter intros held viewers.")
        model.dismiss(lesson)
        #expect(model.state(of: lesson) == .dismissed)
        model.undoSkip()
        #expect(model.state(of: lesson) == .proposed)
    }
}
