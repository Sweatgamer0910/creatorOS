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

// MARK: - Ask about this

/// A video and a channel for "Ask about this", on the fixed test clock.
private struct AskFixture {
    let analyst = AnalystFixture()

    var video: AskSubject { .video(analyst.latest, all: analyst.all) }

    /// Three days old: its first week isn't over.
    var newVideo: AskSubject {
        let published = TestClock.days(-3)
        let video = PublishedVideo(
            id: "new", title: "New one", publishedAt: published,
            captures: [
                VideoCapture(capturedAt: TestClock.days(1, from: published), viewCount: 120),
                VideoCapture(capturedAt: TestClock.days(2, from: published), viewCount: 260),
            ]
        )
        return .video(video, all: analyst.all + [video])
    }

    /// Five daily captures, and a video published on the middle day.
    func channel(publishedDaysAgo: Int = 2) -> AskSubject {
        let views = [1_000, 1_100, 1_150, 1_400, 1_450]
        let history = views.enumerated().map { index, value in
            ChannelSnapshot(
                capturedAt: TestClock.days(index - 4), subscriberCount: 50 + index,
                viewCount: value, videoCount: 10
            )
        }
        let video = PublishedVideo(
            id: "v", title: "Desk tour", publishedAt: TestClock.days(-publishedDaysAgo), captures: []
        )
        return .channel(history: history, videos: [video])
    }

    func facts(_ question: AskQuestion, _ subject: AskSubject) throws -> AskFacts {
        guard case .facts(let facts) = AskRules.resolve(question, subject: subject, now: TestClock.now) else {
            throw AskFixtureError.noFacts(question)
        }
        return facts
    }

    enum AskFixtureError: Error { case noFacts(AskQuestion) }
}

@Suite("Ask about this: what code answers")
struct AskRulesTests {

    private let fixture = AskFixture()

    @Test func suggestionsAreOnlyQuestionsTheNumbersCanAnswer() {
        let suggested = AskRules.suggestions(for: fixture.video, now: TestClock.now)
        // Likes have only two earlier videos to average, and no two
        // captures are a day apart, so those two aren't offered.
        #expect(suggested == [.firstWeek, .videoGrowth, .videoLatest])
        for question in suggested {
            guard case .facts = AskRules.resolve(question, subject: fixture.video, now: TestClock.now) else {
                Issue.record("\(question) was suggested but can't be answered")
                continue
            }
        }
        #expect(AskRules.suggestions(for: fixture.channel(), now: TestClock.now).count == AskRules.suggestionCount)
    }

    @Test func noChannelSuggestsNothingAndSaysWhatWould() {
        let empty = AskSubject.channel(history: [], videos: [])
        #expect(AskRules.suggestions(for: empty, now: TestClock.now).isEmpty)
        guard case .limit(let limit) = AskRules.resolve(.viewsChange, subject: empty, now: TestClock.now) else {
            Issue.record("No channel should be a limit")
            return
        }
        #expect(!limit.wouldAnswer.isEmpty)
    }

    @Test func aTooNewVideoSaysWhenItsFirstWeekEnds() throws {
        #expect(!AskRules.suggestions(for: fixture.newVideo, now: TestClock.now).contains(.firstWeek))
        guard case .limit(let limit) = AskRules.resolve(.firstWeek, subject: fixture.newVideo, now: TestClock.now) else {
            Issue.record("A 3-day-old video has no first week")
            return
        }
        let ends = try #require(Calendar.current.date(byAdding: .day, value: 4, to: TestClock.now))
        #expect(limit.reason.contains(AskRules.day(ends)))
        #expect(limit.wouldAnswer.contains("Ask again"))
    }

    @Test func tooFewEarlierVideosIsALimitNotAGuess() {
        guard case .limit(let limit) = AskRules.resolve(.engagement, subject: fixture.video, now: TestClock.now) else {
            Issue.record("Two earlier videos can't make an average")
            return
        }
        #expect(limit.reason.contains("Only 2"))
    }

    @Test func theFirstWeekAnswerIsCodesOwnMath() throws {
        let facts = try fixture.facts(.firstWeek, fixture.video)
        #expect(facts.sentence == "In its first 7 days it got 900 views, 200 more than the 700 average of your last 3 videos.")
        #expect(facts.kind == .fact)
        #expect(facts.confidence == .high)
        #expect(facts.nextStep == .startIdea)
    }

    @Test func aroundAnUploadSaysWhenNeverWhy() throws {
        let facts = try fixture.facts(.aroundPublish, fixture.channel())
        #expect(facts.evidence.first?.hasPrefix("Published") == true)
        #expect(facts.sentence.contains("from 1,100"))
        #expect(facts.sentence.contains("to 1,400"))
        #expect(facts.nextStep == .openVideo(id: "v", title: "Desk tour"))
        for word in AskHonesty.causal {
            #expect(!facts.sentence.lowercased().contains(word))
        }

        // Published on the first captured day: nothing from before it.
        guard case .limit = AskRules.resolve(.aroundPublish, subject: fixture.channel(publishedDaysAgo: 4), now: TestClock.now) else {
            Issue.record("Without a capture before the upload, there's nothing to compare")
            return
        }
    }

    /// Every sentence code writes uses only numbers from its own evidence,
    /// is a Fact with evidence, and never predicts or gives a cause.
    @Test func codesSentencesOnlyUseTheirEvidence() {
        let subjects = [fixture.video, fixture.newVideo, fixture.channel()]
        var checked = 0
        for subject in subjects {
            for question in AskQuestion.allCases {
                guard case .facts(var facts) = AskRules.resolve(question, subject: subject, now: TestClock.now) else { continue }
                for asksWhy in [false, true] {
                    facts.asksWhy = asksWhy
                    let source = TeamHonesty.normalized(facts.evidence.joined(separator: "\n"))
                    #expect(TeamHonesty.unsupportedNumbers(in: StandupHonesty.digits(facts.plainAnswer), source: source).isEmpty,
                            "\(question): \(facts.plainAnswer)")
                    #expect(facts.kind == .fact)
                    #expect(!facts.evidence.isEmpty)
                    let lowered = " \(facts.plainAnswer.lowercased()) "
                    #expect(!AskRouter.predicting.contains(where: lowered.contains), "\(question) predicts")
                    #expect(!AskHonesty.scoring.contains(where: lowered.contains), "\(question) scores")
                }
                checked += 1
            }
        }
        #expect(checked >= 7)
    }
}

@Suite("Ask about this: routing a typed question")
struct AskRouterTests {

    private let fixture = AskFixture()

    private func limit(_ text: String, _ subject: AskSubject? = nil) -> AskLimit? {
        guard case .limit(let limit) = AskRouter.route(text, subject: subject ?? fixture.video, now: TestClock.now) else { return nil }
        return limit
    }

    @Test(arguments: [
        "What was its click-through rate?",
        "How was retention on this one?",
        "How much money did it make?",
        "Where did the traffic come from?",
        "What ages watch it?",
    ])
    func dataCreatorOSDoesntHaveSaysSoAndWhatWould(text: String) throws {
        let limit = try #require(limit(text))
        #expect(limit.reason.contains("don't include"))
        #expect(limit.wouldAnswer.contains("YouTube Studio"))
    }

    @Test(arguments: [
        "How many views will it get next week?",
        "Can you predict my subscribers?",
        "Is it on track for 10,000 views?",
    ])
    func predictionsAreDeclined(text: String) throws {
        #expect(try #require(limit(text, fixture.channel())).reason.contains("doesn't predict"))
    }

    @Test(arguments: ["Give it a score out of 10", "Rate my video", "What grade would you give this?"])
    func scoresAreDeclined(text: String) throws {
        #expect(try #require(limit(text)).reason.contains("doesn't score"))
    }

    @Test func otherChannelsAreNeverTheComparison() throws {
        let limit = try #require(limit("Is this normal for channels my size?"))
        #expect(limit.reason.contains("own past"))
    }

    @Test func whyKeepsTheNumbersAndFlagsTheQuestion() {
        #expect(AskRouter.route("Why did this one do so well?", subject: fixture.video, now: TestClock.now)
                == .question(.firstWeek, asksWhy: true))
        #expect(AskRouter.route("How many likes did it get?", subject: fixture.video, now: TestClock.now)
                == .question(.engagement, asksWhy: false))
        #expect(AskRouter.route("How are my subscribers doing?", subject: fixture.channel(), now: TestClock.now)
                == .question(.subscribersChange, asksWhy: false))
    }

    @Test func whyIsCarriedOntoTheFacts() throws {
        let route = AskRouter.route("Why did this one do so well?", subject: fixture.video, now: TestClock.now)
        guard case .facts(let facts) = AskRouter.resolve(route, subject: fixture.video, now: TestClock.now) else {
            Issue.record("Expected facts")
            return
        }
        #expect(facts.asksWhy)
        #expect(facts.plainAnswer.hasSuffix("The numbers show what happened, not why."))
    }

    @Test func aQuestionTheNumbersDontCoverSaysWhatTheyDo() throws {
        let limit = try #require(limit("What's the best thumbnail colour?"))
        #expect(limit.wouldAnswer.contains("They cover"))
    }
}

@Suite("Ask about this: the Analyst's wording")
struct AskHonestyTests {

    private let fixture = AskFixture()

    private func wording(
        _ text: String, kind: InsightKind = .fact, asksWhy: Bool = false,
        question: String = "How did it do?", facts: AskFacts? = nil
    ) throws -> AskWording? {
        var facts = try facts ?? fixture.facts(.firstWeek, fixture.video)
        facts.asksWhy = asksWhy
        let request = AskRequest(question: question, facts: facts)
        return AskHonesty.wording(text: text, modelKind: kind, request: request, prompt: AskPrompt.build(request))
    }

    @Test func restatingCodesNumbersKeepsCodesLabel() throws {
        let kept = try #require(try wording("It got 900 views in its first 7 days, 200 more than your average of 700."))
        #expect(kept.kind == .fact)
        #expect(kept.confidence == .high)
    }

    @Test(arguments: [
        "It got 950 views in its first 7 days.",
        "It beat your average by twelve.",
        "It got 900 views, about 30% more than usual.",
    ])
    func anyNumberCodeDidntGiveIsRejected(text: String) throws {
        #expect(try wording(text) == nil)
    }

    @Test(arguments: [
        "It will pass 1,000 views soon.",
        "That's a strong score for a first week.",
        "Its retention must have been good.",
        "That's typical for channels your size.",
    ])
    func predictionsScoresMissingDataAndOtherChannelsAreRejected(text: String) throws {
        #expect(try wording(text) == nil)
    }

    @Test func aReasonNobodyAskedForIsRejected() throws {
        #expect(try wording("It got 900 views because the title was clear.") == nil)
        #expect(try wording("It got 900 views.", kind: .hypothesis) == nil)
    }

    @Test func aReasonWhenAskedWhyIsAnExploratoryHypothesis() throws {
        let guess = try #require(try wording(
            "It got 900 views. The numbers can't show why; the title might have helped.", asksWhy: true
        ))
        #expect(guess.kind == .hypothesis)
        #expect(guess.confidence == .exploratory)

        // Even labeled a fact by the model, a cause makes it a hypothesis.
        let relabeled = try #require(try wording("It got 900 views, likely thanks to the title.", asksWhy: true))
        #expect(relabeled.kind == .hypothesis)
    }

    @Test func aNumberInTheQuestionIsNotData() throws {
        let question = "Did it reach 5,000 views?"
        #expect(try wording("It's at 900, short of 5,000.", question: question) == nil)
        let facts = try fixture.facts(.firstWeek, fixture.video)
        let prompt = AskPrompt.build(AskRequest(question: question, facts: facts))
        #expect(!prompt.context.contains("5,000"))
        #expect(prompt.prompt.contains(question))
    }

    @Test func neverSurerThanCode() throws {
        let base = try fixture.facts(.firstWeek, fixture.video)
        let medium = AskFacts(
            question: base.question, evidence: base.evidence, sentence: base.sentence,
            kind: .fact, confidence: .medium, nextStep: base.nextStep, supportsPattern: false
        )
        let kept = try #require(try wording("It got 900 views in its first 7 days.", facts: medium))
        #expect(kept.confidence == .medium)
    }

    @Test func theSampleEngineIsCheckedTheSameWay() async throws {
        var facts = try fixture.facts(.firstWeek, fixture.video)
        facts.asksWhy = true
        var completed: AskWording?
        for try await event in MockTeamEngine(wordDelay: .zero).phraseAnswer(AskRequest(question: "Why?", facts: facts)) {
            if case .completed(let wording) = event { completed = wording }
        }
        let wording = try #require(completed)
        #expect(wording.kind == .hypothesis)
        #expect(wording.confidence == .exploratory)
    }

    @Test func aHypothesisSavedToMemorySaysSo() {
        let answer = AskAnswer(
            text: "The title might have helped.", kind: .hypothesis, confidence: .exploratory,
            evidence: ["e"], author: .analyst, nextStep: .startIdea, limit: nil
        )
        #expect(answer.memoryText(question: "Why?", subject: "\"Desk tour\"")
                == "Asked about \"Desk tour\": Why? The title might have helped. (A hypothesis, not proven.)")
    }
}

@Suite("Ask about this: kept on this iPhone")
@MainActor
struct AskHistoryTests {

    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "ask-tests-\(UUID().uuidString)")!
    }

    private func entry(_ question: String) -> AskEntry {
        AskEntry(question: question, askedAt: TestClock.now, answer: .from(AskLimit(reason: "r", wouldAnswer: "w")))
    }

    @Test func theLabsToggleStartsOff() {
        #expect(!FeatureFlags.isAskAboutThisOn(defaults()))
    }

    @Test func keepsTheLastTenPerVideoNewestFirst() {
        let history = AskHistory(owner: .device, defaults: defaults())
        for index in 1...12 { history.record(entry("Q\(index)"), for: "video.a") }
        history.record(entry("Other"), for: "video.b")
        let kept = history.entries(for: "video.a")
        #expect(kept.count == AskHistory.limit)
        #expect(kept.first?.question == "Q12")
        #expect(kept.last?.question == "Q3")
        #expect(history.entries(for: "video.b").map(\.question) == ["Other"])
    }

    @Test func survivesARelaunchAndWipesClean() {
        let store = defaults()
        let history = AskHistory(owner: .account, defaults: store)
        let first = entry("Q1")
        history.record(first, for: "channel")
        history.markSaved(first.id, for: "channel")

        let reopened = AskHistory(owner: .account, defaults: store)
        #expect(reopened.entries(for: "channel").first?.isSaved == true)

        reopened.wipe()
        #expect(AskHistory(owner: .account, defaults: store).entries(for: "channel").isEmpty)
    }
}

@Suite("Ask about this: the screen's model")
@MainActor
struct AskModelTests {

    private let fixture = AskFixture()

    // The default mock is made inside, on the main actor: a default argument
    // would be built outside it.
    private func model(engine: any TeamEngine, api: (any CreatorAPI)? = nil) -> AskModel {
        AskModel(
            subject: fixture.video, api: api ?? MockCreatorAPI(latency: .zero), engine: engine,
            history: AskHistory(owner: .device, defaults: UserDefaults(suiteName: "ask-model-\(UUID().uuidString)")!),
            now: { TestClock.now }
        )
    }

    private func settle(_ model: AskModel) async {
        for _ in 0..<500 where model.isAsking { await Task.yield() }
    }

    @Test func oneCardWithCodesEvidenceAndOneNextStep() async throws {
        let model = model(engine: MockTeamEngine(wordDelay: .zero))
        model.ask(.firstWeek)
        await settle(model)
        let shown = try #require(model.shown)
        let facts = try fixture.facts(.firstWeek, fixture.video)
        #expect(shown.answer.author == .sample)
        #expect(shown.answer.evidence == facts.evidence)
        #expect(shown.answer.nextStep == .startIdea)
        #expect(shown.answer.kind == .fact)

        // Asking again replaces the card; the first moves to Earlier.
        model.ask(.videoGrowth)
        await settle(model)
        #expect(model.shown?.question == AskQuestion.videoGrowth.text)
        #expect(model.earlier.map(\.question) == [AskQuestion.firstWeek.text])
    }

    @Test func withoutAppleIntelligenceCodeWordsIt() throws {
        let model = model(engine: UnavailableTeamEngine(availability: .deviceNotEligible))
        model.ask(.firstWeek)
        let shown = try #require(model.shown)
        #expect(shown.answer.author == .code)
        #expect(shown.answer.text == (try fixture.facts(.firstWeek, fixture.video)).plainAnswer)
    }

    @Test func aLimitHasNoStepAndCantBeSaved() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let model = model(engine: MockTeamEngine(wordDelay: .zero), api: api)
        let before = try await api.listMemory().count
        model.draft = "What was its click-through rate?"
        model.askDraft()
        let shown = try #require(model.shown)
        #expect(shown.answer.isLimit)
        #expect(shown.answer.nextStep == nil)
        await model.saveToMemory(shown)
        #expect(try await api.listMemory().count == before)
    }

    @Test func savingKeepsALessonSaysWhoAndMarksIt() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let model = model(engine: MockTeamEngine(wordDelay: .zero), api: api)
        model.ask(.firstWeek)
        await settle(model)
        let shown = try #require(model.shown)
        await model.saveToMemory(shown)
        let saved = try #require(try await api.listMemory().first { $0.text.hasPrefix("Asked about") })
        #expect(saved.category == .lesson)
        #expect(saved.source == .teammate(.analyst))
        #expect(model.shown?.isSaved == true)
    }
}
