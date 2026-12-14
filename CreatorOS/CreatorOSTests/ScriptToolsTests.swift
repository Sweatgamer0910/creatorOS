//
//  ScriptToolsTests.swift
//  CreatorOSTests
//
//  Script Studio's tools: the beat outline, generic-line flags, rule
//  tightening, the style comparison, the Writer's new jobs (fixing a line,
//  matching the creator's style within the token budget) and version
//  history.
//

import Foundation
import Testing
@testable import CreatorOS

private func script(
    id: String = "s",
    hook: String = "", intro: String = "", body: String = "", outro: String = "",
    updatedAt: Date = TestClock.now
) -> Script {
    Script(
        id: id, title: "Title \(id)", hook: hook, intro: intro, body: body, outro: outro,
        hookComplete: false, introComplete: false, bodyComplete: false, outroComplete: false,
        ideaId: nil, updatedAt: updatedAt
    )
}

@Suite("Beat outline")
struct BeatOutlineTests {

    @Test func everyParagraphIsABeatUnderItsSection() {
        let rows = ScriptBeats.rows(for: script(hook: "One.\n\nTwo.", body: "Three."))
        #expect(rows.filter(\.isHeader).count == ScriptSection.allCases.count)
        #expect(ScriptBeats.beats(in: script(hook: "One.\n\nTwo.", body: "Three.")).map(\.text) == ["One.", "Two.", "Three."])
    }

    @Test func movingABeatAcrossSectionsRewritesOnlyThoseSections() {
        let original = script(hook: "One.\n\nTwo.", intro: "Untouched.", body: "Three.")
        let rows = ScriptBeats.rows(for: original)
        // Rows: [hook, One, Two, intro, Untouched, body, Three, outro]
        let moved = ScriptBeats.moving(rows, from: IndexSet(integer: 2), to: 7)
        let updated = ScriptBeats.applying(moved, to: original)
        #expect(updated.hook == "One.")
        #expect(updated.intro == "Untouched.")
        #expect(updated.body == "Three.\n\nTwo.")
    }

    @Test func reorderingKeepsEveryWord() {
        let original = script(body: "A first point.\nA second point.\nA third point.")
        let rows = ScriptBeats.rows(for: original)
        // Rows: [hook, intro, body, first, second, third, outro]
        let moved = ScriptBeats.moving(rows, from: IndexSet(integer: 5), to: 3)
        let updated = ScriptBeats.applying(moved, to: original)
        #expect(updated.body == "A third point.\nA first point.\nA second point.")
        #expect(updated.totalWordCount == original.totalWordCount)
    }

    @Test func identicalParagraphsStayDistinct() {
        let beats = ScriptBeats.beats(in: script(body: "Same.\n\nSame."))
        #expect(Set(beats.map(\.id)).count == 2)
    }
}

@Suite("Generic lines")
struct GenericLineTests {

    @Test func findsStockPhrasesOncePerPhrase() {
        let flags = GenericLines.flags(in: "Let's dive into the numbers.", section: .hook)
        #expect(flags.map(\.match) == ["let's dive into"])
        #expect(flags.first?.rule == .stockPhrase)
    }

    @Test func findsFillerOpenersAndRepeatedWords() {
        let flags = GenericLines.flags(in: "So the camera broke. The camera was new and the camera was cheap.", section: .body)
        #expect(flags.contains { $0.rule == .fillerOpener && $0.match == "so" })
        #expect(flags.contains { $0.rule == .repeatedWord && $0.match == "camera" })
    }

    @Test func plainLinesAreNotFlagged() {
        #expect(GenericLines.flags(in: "Day thirty. This graph made me stop.", section: .hook).isEmpty)
    }
}

@Suite("Rule tightener")
struct RuleTightenerTests {

    @Test func cutsFillerAndShortensPhrases() {
        let result = RuleTightener.tighten("I really just wanted to film it in order to show you.")
        #expect(result.text == "I wanted to film it to show you.")
        #expect(result.changes.contains("Cut \u{201C}really\u{201D}"))
        #expect(result.changes.contains { $0.contains("in order to") })
    }

    @Test func keepsTheCapitalWhenTheFirstWordGoes() {
        #expect(RuleTightener.tighten("Basically we ran out of time.").text == "We ran out of time.")
        #expect(RuleTightener.tighten("In order to win, ship.").text == "To win, ship.")
    }

    @Test func leavesPunctuatedFillerAndPartWordsAlone() {
        // "really," could carry the rhythm; "justice" only contains "just".
        #expect(RuleTightener.tighten("It was really, good.").text == "It was really, good.")
        #expect(RuleTightener.tighten("Justice matters.").didChange == false)
    }

    @Test func keepsLineBreaks() {
        #expect(RuleTightener.tighten("Line one is very long.\nLine two.").text == "Line one is long.\nLine two.")
    }

    @Test func nothingToCutIsNoChange() {
        #expect(!RuleTightener.tighten("Day thirty. This graph made me stop.").didChange)
    }
}

@Suite("Style profile")
struct StyleProfileTests {

    private let chatty = String(repeating: "You'll see it. Isn't it wild? I'm not kidding, you know. ", count: 6)
    private let formal = String(repeating: "The analysis demonstrates that consistent publication schedules produce measurable improvements in audience retention over time. ", count: 4)

    @Test func countsAreComputedFromTheText() throws {
        let profile = try #require(StyleProfile(text: chatty))
        #expect(profile.sentences == 18)
        #expect(profile.questionShare > 0.3)
        #expect(profile.contractionsPer100 > 10)
    }

    @Test func tooFewWordsHasNoProfile() {
        #expect(StyleProfile(text: "Short.") == nil)
    }

    @Test func differencesAreStatedAsCounts() throws {
        let usual = try #require(StyleProfile(text: chatty))
        let section = try #require(StyleProfile(text: formal))
        let lines = section.differences(from: usual)
        #expect(lines.contains { $0.hasPrefix("Sentences here average") })
        #expect(section.differences(from: section).isEmpty)
    }

    @Test func examplesAreTheTwoNewestPastScriptsWithEnoughWords() {
        let scripts = [
            script(id: "current", body: formal, updatedAt: TestClock.now),
            script(id: "old", body: formal, updatedAt: TestClock.days(-30)),
            script(id: "new", body: chatty, updatedAt: TestClock.days(-1)),
            script(id: "short", body: "Too short.", updatedAt: TestClock.days(-2)),
            script(id: "mid", body: chatty, updatedAt: TestClock.days(-10)),
        ]
        let past = StyleExamples.pastScripts(from: scripts, excluding: "current")
        #expect(past.prefix(StyleExamples.count).map(\.id) == ["new", "mid"])
    }

    @Test func excerptsEndOnASentenceWithinTheLimit() {
        let excerpt = StyleExamples.excerpt(of: script(body: formal), limit: 200)
        #expect(excerpt.count <= 200)
        #expect(excerpt.hasSuffix("."))
    }
}

@Suite("Writer: fix a line, match my style")
@MainActor
struct WriterStyleJobTests {

    private func request(_ task: WriterTask, body: String = "Week one was easy.") -> WriterRequest {
        WriterRequest(
            roomID: "r", task: task,
            context: WriterContext(script: script(body: body), brief: "", memory: [])
        )
    }

    @Test func examplesAreForVoiceNotFacts() {
        let examples = ["I got 900 subscribers in a week, which still feels unreal."]
        let built = WriterPrompt.build(request(.matchStyle(.body, examples: examples)), level: 0)
        #expect(built.prompt.contains("900 subscribers"))
        // The honesty check reads `context`, so a number lifted from
        // another video still counts as made up.
        #expect(!built.context.contains("900"))
        let label = TeamHonesty.writerLabel(
            task: .matchStyle(.body, examples: examples), kind: .recommendation, confidence: .high,
            evidence: [], body: "Week one got me 900 subscribers.", sourceText: built.context
        )
        #expect(label.confidence == .exploratory)
    }

    @Test func examplesShrinkWithThePromptLevel() {
        let long = String(repeating: "A sentence about filming. ", count: 60)
        let task = WriterTask.matchStyle(.body, examples: [long, long])
        let sizes = WriterPrompt.levels.map { WriterPrompt.build(request(task), level: $0).prompt.count }
        #expect(sizes == sizes.sorted(by: >))
    }

    @Test func aFixedLineReplacesOnlyThatSentence() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let editor = ScriptEditorModel(
            script: script(body: "So the camera broke. Then I fixed it."), api: api,
            versions: ScriptVersionStore(folder: URL.temporaryDirectory.appending(path: "v-\(UUID().uuidString)")),
            onSaved: { _ in }
        )
        let writer = WriterModel(editor: editor, api: api, engine: MockTeamEngine(wordDelay: .zero))
        writer.run(.fixLine(.body, line: "So the camera broke.", issue: "it opens with the filler \"so\""))
        while writer.isBusy { try await Task.sleep(for: .milliseconds(10)) }
        let proposal = try #require(writer.proposals.first)
        #expect(proposal.contribution.author == .writer)
        writer.accept(proposal)
        #expect(editor.draft.body.hasSuffix("Then I fixed it."))
        #expect(!editor.draft.body.hasPrefix("So "))
    }
}

@Suite("Script tools without AI")
@MainActor
struct ScriptToolsModelTests {

    private func tools(body: String) -> (ScriptToolsModel, ScriptEditorModel) {
        let editor = ScriptEditorModel(
            script: script(body: body), api: MockCreatorAPI(latency: .zero),
            versions: ScriptVersionStore(folder: URL.temporaryDirectory.appending(path: "v-\(UUID().uuidString)")),
            onSaved: { _ in }
        )
        return (ScriptToolsModel(editor: editor), editor)
    }

    @Test func aRuleRewriteChangesTheTextOnlyOnAccept() throws {
        let (tools, editor) = tools(body: "Intro line. I really want to show you this. Outro line.")
        tools.tightenWithRules(.init(section: .body, text: "I really want to show you this."))
        #expect(editor.draft.body.contains("really"))
        let proposal = try #require(tools.ruleProposals.first)
        tools.accept(proposal)
        #expect(editor.draft.body == "Intro line. I want to show you this. Outro line.")
        #expect(tools.ruleProposals.isEmpty)
    }

    @Test func acceptRefusesWhenTheTextMovedOn() throws {
        let (tools, editor) = tools(body: "I really want this.")
        tools.tightenWithRules(.init(section: .body, text: "I really want this."))
        editor.draft.body = "Something else now."
        tools.accept(try #require(tools.ruleProposals.first))
        #expect(editor.draft.body == "Something else now.")
        #expect(tools.message != nil)
    }

    @Test func cuttingAFillerOpenerIsAProposal() throws {
        let (tools, editor) = tools(body: "So the camera broke.")
        tools.showsFlags = true
        let flag = try #require(tools.flags(in: .body).first { $0.rule == .fillerOpener })
        tools.removeOpener(flag)
        tools.accept(try #require(tools.ruleProposals.first))
        #expect(editor.draft.body == "The camera broke.")
    }

    @Test func flagsShowOnlyWhenTurnedOn() {
        let (tools, _) = tools(body: "Let's dive in.")
        #expect(tools.flags(in: .body).isEmpty)
        tools.showsFlags = true
        #expect(!tools.flags(in: .body).isEmpty)
    }
}

@Suite("Version history")
struct VersionHistoryTests {

    private func store() -> ScriptVersionStore {
        ScriptVersionStore(folder: URL.temporaryDirectory.appending(path: "versions-\(UUID().uuidString)"))
    }

    @Test func eachChangedSaveIsKeptNewestFirst() async {
        let store = store()
        await store.record(script(hook: "One"), at: TestClock.days(-2))
        await store.record(script(hook: "Two"), at: TestClock.days(-1))
        let versions = await store.versions(of: "s")
        #expect(versions.map(\.script.hook) == ["Two", "One"])
    }

    @Test func anUnchangedSaveAddsNothing() async {
        let store = store()
        #expect(await store.record(script(hook: "Same")))
        #expect(await store.record(script(hook: "Same")) == false)
        #expect(await store.versions(of: "s").count == 1)
    }

    @Test func onlyTheNewestFiftyAreKept() async {
        let store = store()
        for index in 0..<(ScriptVersionStore.keepNewest + 5) {
            await store.record(script(hook: "Version \(index)"), at: TestClock.days(index))
        }
        let versions = await store.versions(of: "s")
        #expect(versions.count == ScriptVersionStore.keepNewest)
        #expect(versions.last?.script.hook == "Version 5")
    }

    @Test func scriptsAreKeptApartEvenWithOddIDs() async {
        let store = store()
        await store.record(script(id: "a/b", hook: "Slash"))
        await store.record(script(id: "a", hook: "Plain"))
        #expect(await store.versions(of: "a/b").map(\.script.hook) == ["Slash"])
        #expect(await store.versions(of: "a").map(\.script.hook) == ["Plain"])
    }

    @Test @MainActor func restoringKeepsTheCurrentTextAsAVersion() async throws {
        let store = store()
        let editor = ScriptEditorModel(script: script(hook: "Now"), api: MockCreatorAPI(latency: .zero), versions: store, onSaved: { _ in })
        await store.record(script(hook: "Before"), at: TestClock.days(-1))
        let before = try #require(await store.versions(of: "s").first)
        await editor.restore(before)
        #expect(editor.draft.hook == "Before")
        #expect(await store.versions(of: "s").first?.script.hook == "Now")
    }

    @Test @MainActor func savingKeepsAVersion() async {
        let store = store()
        let editor = ScriptEditorModel(script: SampleData.scripts[0], api: MockCreatorAPI(latency: .zero), versions: store, onSaved: { _ in })
        editor.draft.hook = "A new hook."
        editor.draftChanged()
        await editor.saveNow()
        #expect(await store.versions(of: SampleData.scripts[0].id).first?.script.hook == "A new hook.")
    }
}
