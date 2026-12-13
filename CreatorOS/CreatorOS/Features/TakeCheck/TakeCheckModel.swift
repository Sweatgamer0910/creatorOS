//
//  TakeCheckModel.swift
//  CreatorOS
//
//  Take Check for one take: transcribe it on this iPhone (iOS 26), compare
//  it with the script in plain code (TakeAlignment), let the creator mark
//  the best take per section, and post a summary to the room as a Fact
//  from the Director. The video, its audio and the transcript never leave
//  the iPhone; the summary holds only counts, times and the script's own
//  lines, which are already in the room.
//

import Foundation
import Observation

@Observable
@MainActor
final class TakeCheckModel {

    enum Phase: Equatable {
        /// Checking if this take was transcribed before.
        case loading
        /// Ready to check; nothing has been transcribed yet.
        case idle
        /// The room has no script to compare with.
        case noScript
        /// Take Check can't run here (older iOS, unsupported iPhone or
        /// language). The message says why.
        case unavailable(String)
        case working(String, progress: Double?)
        case failed(String)
        case ready(TakeReport)
    }

    let take: FilmingTake
    let takeNumber: Int
    let library: TakeLibrary
    private(set) var phase: Phase = .loading
    private(set) var isSending = false
    /// Set once this check was posted to the room, so it isn't sent twice.
    private(set) var sentSummary: String?
    var errorMessage: String?

    private let passages: [ScriptPassage]
    private let onSend: ((NewContribution) async throws -> Void)?

    init(
        take: FilmingTake,
        takeNumber: Int,
        script: Script?,
        library: TakeLibrary,
        onSend: ((NewContribution) async throws -> Void)?
    ) {
        self.take = take
        self.takeNumber = takeNumber
        self.library = library
        self.onSend = onSend
        passages = (script?.readableSections ?? []).map { ScriptPassage(section: $0.section, text: $0.text) }
    }

    var canSend: Bool { onSend != nil }

    var report: TakeReport? {
        if case .ready(let report) = phase { report } else { nil }
    }

    /// The take as the library has it now (its best-take marks change).
    var currentTake: FilmingTake {
        library.takes.first { $0.id == take.id } ?? take
    }

    // MARK: Loading

    func load() async {
        guard !passages.isEmpty else {
            phase = .noScript
            return
        }
        if let words = library.transcript(for: take) {
            await compare(words)
            return
        }
        if #available(iOS 26.0, *) {
            switch await TakeTranscriber.availability() {
            case .ready: phase = .idle
            case .unsupportedDevice: phase = .unavailable(Self.unsupportedDeviceMessage)
            case .unsupportedLanguage: phase = .unavailable(TakeTranscriberError.unsupportedLanguage.localizedDescription)
            }
        } else {
            phase = .unavailable("Take Check needs iOS 26 or later, which transcribes takes on this iPhone. Update iOS in Settings to use it.")
        }
    }

    static let unsupportedDeviceMessage = "This iPhone can't run Apple's on-device speech model, so Take Check isn't available. Your takes still play and save as usual."

    // MARK: Checking

    func check() async {
        guard #available(iOS 26.0, *) else { return }
        guard case .ready(let locale) = await TakeTranscriber.availability() else {
            phase = .unavailable(Self.unsupportedDeviceMessage)
            return
        }
        phase = .working("Getting ready…", progress: nil)
        do {
            let words = try await TakeTranscriber.transcribe(
                movieAt: library.url(for: take), locale: locale
            ) { [weak self] stage in
                Task { @MainActor [self] in self?.show(stage) }
            }
            try? library.saveTranscript(words, for: take)
            await compare(words)
        } catch is CancellationError {
            phase = .idle
        } catch {
            phase = .failed((error as? LocalizedError)?.errorDescription
                ?? "The take couldn't be transcribed. Check that your iPhone has free space, then try again.")
            Haptics.error()
        }
    }

    @available(iOS 26.0, *)
    private func show(_ stage: TakeTranscriber.Stage) {
        guard case .working = phase else { return }
        switch stage {
        case .preparingModel:
            phase = .working("Getting the speech model ready…", progress: nil)
        case .readingAudio:
            phase = .working("Reading the take's audio…", progress: nil)
        case .transcribing(let progress):
            phase = .working("Transcribing on this iPhone…", progress: progress)
        }
    }

    /// Shows the check for a transcript made elsewhere (previews, tests).
    func show(transcript words: [TimedWord]) async {
        await compare(words)
    }

    private func compare(_ words: [TimedWord]) async {
        guard !words.isEmpty else {
            phase = .failed("No speech was heard in this take.")
            return
        }
        let passages = passages
        // The alignment is plain arithmetic but can be large; keep it off
        // the main thread.
        let report = await Task.detached(priority: .userInitiated) {
            TakeAlignment.report(passages: passages, words: words)
        }.value
        if let report {
            phase = .ready(report)
            Haptics.success()
        } else {
            phase = .failed("This take and script are too long to compare on this iPhone. Try a shorter take.")
        }
    }

    // MARK: Best take

    func isBest(_ section: ScriptSection) -> Bool {
        currentTake.bestFor.contains(section)
    }

    /// The room's other take that holds this section, if any.
    func otherBest(for section: ScriptSection) -> FilmingTake? {
        guard let best = library.bestTake(for: section, in: take.roomID), best.id != take.id else { return nil }
        return best
    }

    func toggleBest(_ section: ScriptSection) {
        library.setBest(!isBest(section), take: currentTake, for: section)
        Haptics.selection()
    }

    // MARK: Sending

    var summary: NewContribution? {
        guard let report else { return nil }
        return TakeCheckSummary.contribution(
            report: report, take: currentTake, takeNumber: takeNumber,
            bestSections: currentTake.bestFor
        )
    }

    /// True when the summary would say something the room hasn't seen.
    var hasUnsentChanges: Bool { summary?.body != sentSummary }

    func send() async {
        guard let onSend, let summary, !isSending else { return }
        isSending = true
        defer { isSending = false }
        do {
            try await onSend(summary)
            sentSummary = summary.body
            Haptics.success()
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
        }
    }
}

// MARK: - Summary

/// The room's copy of a Take Check, written by code from the report. It
/// holds counts, times and the script's own lines only: never the
/// transcript, so what the creator said in a take stays on the iPhone.
nonisolated enum TakeCheckSummary {

    /// Most skipped lines quoted per section; the rest are counted.
    static let quotedLinesPerSection = 3

    static func contribution(
        report: TakeReport,
        take: FilmingTake,
        takeNumber: Int,
        bestSections: Set<ScriptSection>
    ) -> NewContribution {
        NewContribution(
            roomID: take.roomID,
            author: .director,
            kind: .fact,
            // Automatic transcripts mishear words, and a misheard word can
            // look like a skip. Medium, not High.
            confidence: .medium,
            evidence: evidence(report: report, take: take, takeNumber: takeNumber),
            body: body(report: report, take: take, takeNumber: takeNumber, bestSections: bestSections),
            target: .takes
        )
    }

    static func body(
        report: TakeReport, take: FilmingTake, takeNumber: Int, bestSections: Set<ScriptSection>
    ) -> String {
        var lines = ["Take check: Take \(takeNumber) (\(time(take.duration)))."]
        if let pace = report.wordsPerMinute {
            lines.append("Overall: \(pace) words per minute.")
        }
        for section in report.sections {
            lines.append(describe(section))
        }
        let best = ScriptSection.allCases.filter(bestSections.contains)
        if !best.isEmpty {
            lines.append("Marked best take for: \(best.map(\.title).formatted(.list(type: .and))).")
        }
        return lines.joined(separator: "\n")
    }

    static func evidence(report: TakeReport, take: FilmingTake, takeNumber: Int) -> [String] {
        let filmed = take.createdAt.formatted(date: .abbreviated, time: .omitted)
        let scriptWords = report.sections.reduce(0) { $0 + $1.scriptWordCount }
        return [
            "Transcribed on this iPhone from Take \(takeNumber) (\(time(take.duration)), \(take.source == .imported ? "imported" : "filmed") \(filmed))",
            "Compared word by word with the script: \(report.matchedWordCount) of \(scriptWords) script words heard",
        ]
    }

    private static func describe(_ section: TakeReport.SectionResult) -> String {
        guard section.isInTake else { return "\(section.section.title): not in this take." }
        var parts: [String] = []
        if let pace = section.wordsPerMinute { parts.append("\(pace) wpm") }

        if section.skipped.isEmpty {
            parts.append("every line read")
        } else {
            let quoted = section.skipped.prefix(quotedLinesPerSection).map { "\"\($0.text)\"" }
            var skipped = "\(count(section.skipped.count, "line")) skipped: \(quoted.joined(separator: " "))"
            let more = section.skipped.count - quoted.count
            if more > 0 { skipped += " and \(more) more" }
            parts.append(skipped)
        }
        if !section.added.isEmpty {
            let times = section.added.map { time($0.start) }.formatted(.list(type: .and))
            parts.append("\(count(section.added.count, "ad-lib")) at \(times)")
        }
        if !section.pauses.isEmpty {
            let pauses = section.pauses.map { "\(seconds($0.duration)) at \(time($0.start))" }
            parts.append("\(count(section.pauses.count, "long pause")) (\(pauses.formatted(.list(type: .and))))")
        }
        return "\(section.section.title): \(parts.joined(separator: "; "))."
    }

    static func count(_ n: Int, _ noun: String) -> String {
        "\(n) \(noun)\(n == 1 ? "" : "s")"
    }

    /// "1:05", to the nearest second (so 3.9999 s from adding up word
    /// times reads as 0:04).
    static func time(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// "3 s"
    static func seconds(_ duration: TimeInterval) -> String {
        "\(Int(duration.rounded())) s"
    }
}
