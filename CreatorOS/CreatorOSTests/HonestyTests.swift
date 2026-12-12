//
//  HonestyTests.swift
//  CreatorOSTests
//
//  The product's honesty rules (CLAUDE.md, "AI and insight honesty" and
//  "The team"): every contribution is labeled; a Fact needs evidence or it
//  becomes a Hypothesis at Exploratory; evidence must come from what the
//  tools returned; numbers come from code, never the model. Pure code: no
//  on-device model is involved.
//

import Foundation
import Testing
@testable import CreatorOS

// MARK: - Contributions

@Suite("Contribution labels")
struct ContributionLabelTests {

    private func contribution(
        kind: InsightKind, confidence: InsightConfidence, evidence: [String]
    ) -> Contribution {
        Contribution(
            id: "k", roomID: "r1", author: .researcher, kind: kind, confidence: confidence,
            evidence: evidence, body: "Body", target: .brief, createdAt: .now
        )
    }

    @Test func aFactWithoutEvidenceBecomesAnExploratoryHypothesis() {
        let made = contribution(kind: .fact, confidence: .high, evidence: [])
        #expect(made.kind == .hypothesis)
        #expect(made.confidence == .exploratory)
    }

    @Test func blankEvidenceDoesNotCount() {
        let made = contribution(kind: .fact, confidence: .high, evidence: ["  ", "\n"])
        #expect(made.kind == .hypothesis)
        #expect(made.confidence == .exploratory)
        #expect(made.evidence.isEmpty)
    }

    @Test(arguments: [InsightKind.pattern, .recommendation, .hypothesis])
    func anyClaimWithoutEvidenceIsCappedAtExploratory(kind: InsightKind) {
        let made = contribution(kind: kind, confidence: .high, evidence: [])
        #expect(made.kind == kind)
        #expect(made.confidence == .exploratory)
    }

    @Test func aFactWithEvidenceKeepsItsLabel() {
        let made = contribution(kind: .fact, confidence: .high, evidence: ["Channel snapshot: 41 public videos"])
        #expect(made.kind == .fact)
        #expect(made.confidence == .high)
    }

    /// The rule holds for contributions from the server too, so stored data
    /// can't show a Fact without evidence.
    @Test func decodingAppliesTheSameRule() throws {
        let json = """
            {"id":"k9","roomId":"r1","author":"writer","kind":"fact","confidence":"high",\
            "evidence":[],"body":"Views doubled.","target":"brief","status":"proposed",\
            "createdAt":"2026-12-11T09:30:00Z"}
            """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(Contribution.self, from: Data(json.utf8))
        #expect(decoded.kind == .hypothesis)
        #expect(decoded.confidence == .exploratory)
    }

    @Test func sampleContributionsAreAllHonestlyLabeled() {
        for contribution in SampleData.contributions {
            let honest = Contribution.honestLabel(
                kind: contribution.kind, confidence: contribution.confidence, evidence: contribution.evidence
            )
            #expect(honest.kind == contribution.kind, "\(contribution.id)")
            #expect(honest.confidence == contribution.confidence, "\(contribution.id)")
        }
    }
}

// MARK: - TeamHonesty

@Suite("Team honesty")
struct TeamHonestyTests {

    private let source = """
        Channel snapshot: 41 public videos, 1,251 subscribers.
        Channel Memory (Format): cold open on the result.
        """

    @Test func evidenceTheToolsNeverReturnedIsDropped() {
        let verified = TeamHonesty.verifiedEvidence(
            ["Channel snapshot: 41 public videos", "Your audience loves long videos"],
            sourceText: source
        )
        #expect(verified == ["Channel snapshot: 41 public videos"])
    }

    @Test func aFaithfulQuoteStillMatches() {
        // Different case, extra spaces, trailing punctuation.
        let verified = TeamHonesty.verifiedEvidence(
            ["channel  MEMORY (format): cold open on the result."],
            sourceText: source
        )
        #expect(verified.count == 1)
    }

    @Test func anInventedNumberMakesTheClaimAnExploratoryHypothesis() {
        let label = TeamHonesty.label(
            kind: .fact, confidence: .high,
            evidence: ["Channel snapshot: 41 public videos"],
            body: "You have 41 videos and 3,000 subscribers.",
            sourceText: source
        )
        #expect(label.kind == .hypothesis)
        #expect(label.confidence == .exploratory)
    }

    @Test func numbersFromTheSourcePassWithOrWithoutGrouping() {
        #expect(TeamHonesty.unsupportedNumbers(in: "You have 1251 subscribers", source: source).isEmpty)
        #expect(TeamHonesty.unsupportedNumbers(in: "You have 1,251 subscribers", source: source).isEmpty)
        #expect(TeamHonesty.unsupportedNumbers(in: "41 videos, 42 soon", source: source) == ["42"])
    }

    @Test func aSupportedFactKeepsItsLabel() {
        let label = TeamHonesty.label(
            kind: .fact, confidence: .high,
            evidence: ["Channel snapshot: 41 public videos"],
            body: "You have 41 public videos.",
            sourceText: source
        )
        #expect(label.kind == .fact)
        #expect(label.confidence == .high)
        #expect(label.evidence == ["Channel snapshot: 41 public videos"])
    }

    @Test func aFactWhoseOnlyEvidenceIsMadeUpBecomesAHypothesis() {
        let label = TeamHonesty.label(
            kind: .fact, confidence: .high,
            evidence: ["A study says hooks matter"],
            body: "Hooks matter.",
            sourceText: source
        )
        #expect(label.kind == .hypothesis)
        #expect(label.confidence == .exploratory)
        #expect(label.evidence.isEmpty)
    }

    @Test func draftedScriptTextIsAlwaysARecommendation() {
        let label = TeamHonesty.writerLabel(
            task: .nextBeat(.body), kind: .fact, confidence: .high,
            evidence: ["Channel Memory (Format): cold open on the result"],
            body: "Open on the result.", sourceText: source
        )
        #expect(label.kind == .recommendation)
    }

    @Test func writerNotesKeepTheirKindButStillFollowTheRules() {
        let note = TeamHonesty.writerLabel(
            task: .pacingNote(.body), kind: .fact, confidence: .high,
            evidence: [], body: "The middle drags.", sourceText: source
        )
        #expect(note.kind == .hypothesis)
        #expect(note.confidence == .exploratory)
    }
}

// MARK: - The Producer's standup

@Suite("Standup honesty")
struct StandupHonestyTests {

    private let rows = [
        StandupRow(
            id: "due-c3", section: .due, title: "Thumbnail teardown",
            detail: "Editing · Due in 5 days", destination: nil
        ),
        StandupRow(
            id: "stuck-r3", section: .stuck, title: "Studio tour",
            detail: "Idea · No change in 9 days", destination: nil
        ),
    ]

    @Test func spelledOutNumbersAreCheckedAsDigits() {
        #expect(StandupHonesty.digits("Three days left, twelve to go.") == "3 days left, 12 to go.")
        #expect(StandupHonesty.digits("One room is waiting") == "One room is waiting")
    }

    @Test func aLineKeepsOnlyTheRowsOwnNumbers() {
        let lines = StandupHonesty.lines(
            for: [
                (row: 1, text: "The teardown edit is due in 5 days."),
                (row: 2, text: "Studio tour hasn't moved in 3 days."),
            ],
            rows: rows
        )
        #expect(lines == ["due-c3": "The teardown edit is due in 5 days."])
    }

    @Test func aSpelledOutInventedNumberIsCaught() {
        let lines = StandupHonesty.lines(for: [(row: 1, text: "Due in three days.")], rows: rows)
        #expect(lines.isEmpty)
    }

    @Test func linesForRowsThatDontExistOrRunLongAreDropped() {
        let lines = StandupHonesty.lines(
            for: [
                (row: 0, text: "No row zero."),
                (row: 3, text: "No row three."),
                (row: 2, text: String(repeating: "Long ", count: 40)),
                (row: 2, text: "   "),
            ],
            rows: rows
        )
        #expect(lines.isEmpty)
    }

    @Test func theOpeningIsNeverAPatternAndNeedsEvidence() {
        let request = StandupRequest(rows: rows)
        let prompt = StandupPrompt.build(request, level: 0)

        let supported = StandupHonesty.phrasing(
            opening: "One edit is due this week.", kind: .pattern, confidence: .high,
            evidence: ["Due: Thumbnail teardown. Editing · Due in 5 days"], phrased: [],
            request: request, prompt: prompt, level: 0
        )
        #expect(supported.kind == .fact)
        #expect(supported.confidence == .high)

        let unsupported = StandupHonesty.phrasing(
            opening: "One edit is due this week.", kind: .fact, confidence: .high,
            evidence: [], phrased: [], request: request, prompt: prompt, level: 0
        )
        #expect(unsupported.kind == .hypothesis)
        #expect(unsupported.confidence == .exploratory)

        let invented = StandupHonesty.phrasing(
            opening: "Four videos are due.", kind: .fact, confidence: .high,
            evidence: ["Due: Thumbnail teardown. Editing · Due in 5 days"], phrased: [],
            request: request, prompt: prompt, level: 0
        )
        #expect(invented.kind == .hypothesis)
        #expect(invented.confidence == .exploratory)
    }
}

// MARK: - The Analyst

@Suite("Analyst honesty")
struct AnalystHonestyTests {

    private let fixture = AnalystFixture()

    private func lesson(
        _ text: String, kind: InsightKind = .fact, confidence: InsightConfidence = .high,
        evidence: [String]? = nil, context: AnalystContext? = nil
    ) -> AnalystLesson? {
        let context = context ?? fixture.context
        let prompt = AnalystPrompt.build(AnalystRequest(context: context), level: 0)
        return AnalystHonesty.lesson(
            text: text, kind: kind, confidence: confidence,
            evidence: evidence ?? [AnalystText.line(for: context.comparisons[0])],
            context: context, prompt: prompt
        )
    }

    @Test func aLessonThatRestatesTheNumbersKeepsItsLabel() throws {
        let kept = try #require(lesson("This video got 900 views in its first 7 days."))
        #expect(kept.kind == .fact)
        #expect(kept.confidence == .high)
    }

    @Test func anInventedNumberMakesTheLessonAnExploratoryHypothesis() throws {
        let kept = try #require(lesson("This video got 5,000 views in its first 7 days."))
        #expect(kept.kind == .hypothesis)
        #expect(kept.confidence == .exploratory)
    }

    @Test(arguments: [
        "Your click-through rate was strong.",
        "Retention held up well.",
        "Watch time grew.",
        "Impressions were up.",
        "Revenue followed the views.",
    ])
    func lessonsAboutDataTheAnalystDoesntHaveAreDropped(text: String) {
        #expect(lesson(text) == nil)
    }

    @Test(arguments: ["This video scores 8/10.", "A strong rating for this one.", "Grade: A."])
    func lessonsThatInventAScoreAreDropped(text: String) {
        #expect(lesson(text) == nil)
    }

    @Test func aPatternNeedsSeveralVideosBehindIt() throws {
        let enough = try #require(lesson("Videos like this beat your average.", kind: .pattern, confidence: .medium))
        #expect(enough.kind == .pattern)

        let thin = fixture.context(withPrevious: 2)
        let tooFew = try #require(lesson(
            "Videos like this beat your average.", kind: .pattern, confidence: .medium,
            evidence: [], context: thin
        ))
        #expect(tooFew.kind == .hypothesis)
        #expect(tooFew.confidence == .exploratory)
    }

    @Test func savedOrRepeatedLessonsAreDroppedAndAtMostThreeKept() {
        let make = { (text: String) in
            AnalystLesson(kind: .recommendation, confidence: .medium, evidence: ["e"], text: text)
        }
        let kept = AnalystHonesty.distinct(
            [make("Open on the result."), make("open on the result"), make("Film shorter."),
             make("Already saved."), make("Try a list title."), make("Post on Fridays.")],
            saved: ["Already saved"]
        )
        #expect(kept.map(\.text) == ["Open on the result.", "Film shorter.", "Try a list title."])
    }

    @Test func aHypothesisSavedToMemorySaysSo() {
        let guess = AnalystLesson(kind: .hypothesis, confidence: .exploratory, evidence: [], text: "The title might have helped.")
        #expect(guess.memoryText == "The title might have helped. (A hypothesis, not proven.)")
        let fact = AnalystLesson(kind: .fact, confidence: .high, evidence: ["e"], text: "900 views.")
        #expect(fact.memoryText == "900 views.")
    }

    @Test func thePromptOnlyStatesRealCounts() {
        let prompt = AnalystPrompt.build(AnalystRequest(context: fixture.context), level: 0).context
        #expect(prompt.contains("Views in the first 7 days: 900."))
        #expect(prompt.contains("Average of your last 3 videos: 700."))
        // Comments were never captured for this video, so they're not mentioned.
        #expect(!prompt.contains("Comments in the first"))
    }
}
