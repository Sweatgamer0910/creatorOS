//
//  TeamEngine.swift
//  CreatorOS
//
//  The seam between screens and the AI team, like CreatorAPI is for data.
//  Screens read `@Environment(\.teamEngine)` and never know whether answers
//  come from Apple's on-device model (OnDeviceTeamEngine) or canned sample
//  text (MockTeamEngine).
//
//  This file has no FoundationModels dependency, so it builds and runs on
//  every iOS version the app supports. Everything that needs iOS 26 lives
//  behind `if #available(iOS 26, *)`.
//

import SwiftUI

// MARK: - Engine

nonisolated protocol TeamEngine: Sendable {
    /// Whether drafting can run right now. Check before showing team
    /// actions; when it isn't `.ready`, show TeamUnavailableView instead.
    var availability: TeamAvailability { get }

    /// True for MockTeamEngine. Screens must label sample answers as such.
    var usesSampleAnswers: Bool { get }

    /// One teammate drafts one contribution. The stream yields `.partial`
    /// as the text is written, then exactly one `.completed`. Nothing is
    /// saved: the caller stores the result with CreatorAPI.createContribution
    /// as a proposal, and only the creator can accept it.
    func draft(_ request: DraftRequest) -> AsyncThrowingStream<DraftEvent, Error>

    /// The Writer does one small Script Studio job (WriterTask) from the
    /// context in the request, with no tools. Same events as `draft`, except
    /// `.alternateHooks` completes three times, once per hook. The engine
    /// sizes the prompt to fit the context window, or throws
    /// `TeamError.tooLong`.
    func write(_ request: WriterRequest) -> AsyncThrowingStream<DraftEvent, Error>

    /// The Researcher does one job (ResearchTask) from the context in the
    /// request: no tools, no web. Same events as `draft`, one `.completed`.
    func research(_ request: ResearchRequest) -> AsyncThrowingStream<DraftEvent, Error>

    /// The Packager does one job (PackagingTask): no tools, words only.
    /// `.titles` completes once per title (five); the thumbnail brief once.
    func package(_ request: PackagingRequest) -> AsyncThrowingStream<DraftEvent, Error>

    /// The Director plans shots for one script section, beat by beat. One
    /// `.completed` whose body is shot-list lines. (The filming checklist is
    /// rules-based and never comes from here.)
    func direct(_ request: DirectorRequest) -> AsyncThrowingStream<DraftEvent, Error>

    /// The Producer words Home's standup. The rows come from code
    /// (ProducerStandup) and stay as they are; this only adds an opening and
    /// friendlier lines, checked by StandupHonesty. Yields `.partial` as the
    /// opening is written, then one `.completed`.
    func phraseStandup(_ request: StandupRequest) -> AsyncThrowingStream<StandupEvent, Error>

    /// The Analyst writes one to three lessons from lines code computed
    /// from YouTube's counts (AnalystContext). Each `.completed` lesson is
    /// already checked by AnalystHonesty; nothing is saved until the
    /// creator keeps it.
    func analyze(_ request: AnalystRequest) -> AsyncThrowingStream<LessonEvent, Error>

    /// The Analyst rewords code's answer to one "Ask about this" question
    /// (AskFacts). Yields `.partial` as it's written, then one `.completed`
    /// already checked by AskHonesty; throws `TeamError.noAnswer` when the
    /// wording can't be shown, and the caller shows code's sentence.
    func phraseAnswer(_ request: AskRequest) -> AsyncThrowingStream<AskEvent, Error>
}

/// What the team can do on this device right now.
nonisolated enum TeamAvailability: Equatable, Sendable {
    case ready
    /// This iPhone doesn't support Apple Intelligence.
    case deviceNotEligible
    /// Supported, but Apple Intelligence is turned off in Settings.
    case appleIntelligenceOff
    /// Turned on, but the model is still downloading or the system is busy.
    case modelNotReady
    /// iOS is older than 26, which introduced the on-device model.
    case unsupportedOS

    var isReady: Bool { self == .ready }

    /// For TeamUnavailableView. Says what's going on and what (if anything)
    /// the person can do about it.
    var explanation: String {
        switch self {
        case .ready:
            "The team is ready."
        case .deviceNotEligible:
            "The team runs on Apple Intelligence, which this iPhone doesn't support. Everything else in CreatorOS works as usual."
        case .appleIntelligenceOff:
            "Turn on Apple Intelligence in the Settings app to work with the team."
        case .modelNotReady:
            "Apple Intelligence is still getting ready on this iPhone. Try again in a little while."
        case .unsupportedOS:
            "The team needs iOS 26 or later. Update your iPhone to work with it."
        }
    }
}

// MARK: - Requests and results

/// Ask one teammate for one contribution in one room. Keep it to one beat
/// or one brief: the on-device context window is small.
nonisolated struct DraftRequest: Hashable, Sendable {
    var teammate: Teammate
    var roomID: VideoRoom.ID
    /// What the contribution is about. The teammate reads it with tools.
    var target: ContributionTarget
    /// Optional direction from the creator ("make it funnier").
    var note: String?
}

nonisolated enum DraftEvent: Hashable, Sendable {
    /// Text so far. Labels appear once the teammate has committed to them.
    case partial(PartialDraft)
    /// The finished, honestly labeled proposal, ready to save.
    case completed(NewContribution)
}

/// A contribution while it's being written, for presence pills and
/// line-by-line streaming.
nonisolated struct PartialDraft: Hashable, Sendable {
    var teammate: Teammate
    var target: ContributionTarget
    /// Nil until the teammate has chosen them. Already passed through the
    /// evidence rule, so a partial never looks surer than the final will.
    var kind: InsightKind?
    var confidence: InsightConfidence?
    var evidence: [String]
    var body: String
}

nonisolated enum TeamError: LocalizedError, Equatable {
    case unavailable(TeamAvailability)
    /// The model declined or couldn't produce a usable answer.
    case noAnswer
    /// Even the smallest version of the request didn't fit the on-device
    /// context window.
    case tooLong

    var errorDescription: String? {
        switch self {
        case .unavailable(let availability): availability.explanation
        case .noAnswer: "The team couldn't come up with something for that. Try asking differently."
        case .tooLong: "That's too much for the Writer to read at once on this iPhone. Try a single paragraph, or split the section."
        }
    }
}

// MARK: - Honesty

/// The rules every draft passes through before anyone sees it, whichever
/// engine wrote it. Code decides the label; the model only proposes one.
nonisolated enum TeamHonesty {

    /// The Writer's label. Drafted script text is always a Recommendation
    /// (a line to consider, not a claim about the world); notes keep the
    /// kind the model chose. Both go through `label` first.
    static func writerLabel(
        task: WriterTask,
        kind: InsightKind,
        confidence: InsightConfidence,
        evidence: [String],
        body: String,
        sourceText: String
    ) -> (kind: InsightKind, confidence: InsightConfidence, evidence: [String]) {
        let label = label(kind: kind, confidence: confidence, evidence: evidence, body: body, sourceText: sourceText)
        return (task.isNote ? label.kind : .recommendation, label.confidence, label.evidence)
    }

    /// Final label for a draft.
    /// - Evidence that doesn't appear in what the tools actually returned
    ///   is dropped (a teammate can't cite something it never read).
    /// - A number in the body that no tool returned means the model made it
    ///   up, so the claim becomes a Hypothesis at Exploratory.
    /// - Then Contribution's rule: no evidence means Exploratory, and a
    ///   Fact without evidence becomes a Hypothesis.
    static func label(
        kind: InsightKind,
        confidence: InsightConfidence,
        evidence: [String],
        body: String,
        sourceText: String
    ) -> (kind: InsightKind, confidence: InsightConfidence, evidence: [String]) {
        let verified = verifiedEvidence(evidence, sourceText: sourceText)
        if !unsupportedNumbers(in: body, source: normalized(sourceText)).isEmpty {
            return (kind == .fact ? .hypothesis : kind, .exploratory, verified)
        }
        let label = Contribution.honestLabel(kind: kind, confidence: confidence, evidence: verified)
        return (label.kind, label.confidence, verified)
    }

    /// The evidence items that really appear in what the tools returned.
    static func verifiedEvidence(_ evidence: [String], sourceText: String) -> [String] {
        let source = normalized(sourceText)
        return evidence.filter { item in
            let text = normalized(item)
            return !text.isEmpty && source.contains(text)
        }
    }

    /// Numbers in `text` that never appeared in the source.
    static func unsupportedNumbers(in text: String, source: String) -> [String] {
        let sourceNumbers = Set(numbers(in: source))
        return numbers(in: text).filter { !sourceNumbers.contains($0) }
    }

    private static func numbers(in text: String) -> [String] {
        text.matches(of: /\d+(?:[.,]\d+)*/).map { String($0.output).replacingOccurrences(of: ",", with: "") }
    }

    /// Lowercased, curly quotes straightened, whitespace collapsed, and
    /// trailing punctuation dropped, so a faithful quote still matches.
    static func normalized(_ text: String) -> String {
        text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{201C}", with: "\"")
            .replacingOccurrences(of: "\u{201D}", with: "\"")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ".;:!? "))
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The team engine for native screens. CreatorOSApp sets it at the
    /// root; previews get the mock by default.
    @Entry var teamEngine: any TeamEngine = MockTeamEngine()
}

/// Picks the engine for this device.
@MainActor
enum TeamEngines {
    /// Release builds always use the real engine, which reports honestly
    /// when the team can't run (TeamUnavailableView, never canned text).
    /// Debug builds fall back to MockTeamEngine so the Simulator and older
    /// iPhones can exercise team screens during development.
    static func make(api: any CreatorAPI) -> any TeamEngine {
        #if DEBUG
        // UI tests get the same sample drafts on every Simulator, all at
        // once: nothing streams or shimmers while a test taps.
        if UITestMode.isActive { return MockTeamEngine(wordDelay: .zero) }
        #endif
        if #available(iOS 26, *) {
            let engine = OnDeviceTeamEngine(data: TeamReadOnlyData(api: api))
            #if DEBUG
            if !engine.availability.isReady { return MockTeamEngine() }
            #endif
            return engine
        }
        #if DEBUG
        return MockTeamEngine()
        #else
        return UnavailableTeamEngine(availability: .unsupportedOS)
        #endif
    }
}

/// For iOS 17 to 25: reports why the team can't run, and never drafts.
nonisolated struct UnavailableTeamEngine: TeamEngine {
    let availability: TeamAvailability
    var usesSampleAnswers: Bool { false }

    func draft(_ request: DraftRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }

    func write(_ request: WriterRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }

    func research(_ request: ResearchRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }

    func package(_ request: PackagingRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }

    func direct(_ request: DirectorRequest) -> AsyncThrowingStream<DraftEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }

    func phraseStandup(_ request: StandupRequest) -> AsyncThrowingStream<StandupEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }

    func analyze(_ request: AnalystRequest) -> AsyncThrowingStream<LessonEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }

    func phraseAnswer(_ request: AskRequest) -> AsyncThrowingStream<AskEvent, Error> {
        AsyncThrowingStream { $0.finish(throwing: TeamError.unavailable(availability)) }
    }
}
