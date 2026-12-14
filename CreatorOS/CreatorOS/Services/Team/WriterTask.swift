//
//  WriterTask.swift
//  CreatorOS
//
//  What the Writer can do in Script Studio, and the small, self-contained
//  prompt for each job. Every request covers one section (or one paragraph)
//  plus the brief and a slice of Channel Memory, so it fits the on-device
//  context window. Code builds the context and does any counting; the model
//  only phrases (CLAUDE.md, "The team").
//
//  No FoundationModels dependency: the mock engine uses this too.
//

import Foundation

/// One small job for the Writer.
nonisolated enum WriterTask: Hashable, Sendable {
    /// Three to five beats for one section.
    case outline(ScriptSection)
    /// The next one to three sentences of one section.
    case nextBeat(ScriptSection)
    /// Three different hooks. Each becomes its own proposal.
    case alternateHooks
    /// A shorter version of one paragraph the creator picked.
    case tighten(ScriptSection, paragraph: String)
    /// A margin note on where a section drags or rushes.
    case pacingNote(ScriptSection)
    /// A margin note on whether the outro delivers what the hook promised.
    case payoffNote
    /// A new version of one sentence the rules flagged as generic
    /// (GenericLines). `issue` says what was found, in code's words.
    case fixLine(ScriptSection, line: String, issue: String)
    /// The whole section rewritten to sound like the creator's past
    /// scripts. `examples` are short excerpts from two of them
    /// (StyleExamples), clipped further at smaller prompt levels.
    case matchStyle(ScriptSection, examples: [String])

    /// The section whose margin the result appears in.
    var section: ScriptSection {
        switch self {
        case .outline(let section), .nextBeat(let section),
             .tighten(let section, _), .pacingNote(let section),
             .fixLine(let section, _, _), .matchStyle(let section, _):
            section
        case .alternateHooks: .hook
        case .payoffNote: .outro
        }
    }

    var target: ContributionTarget { .script(section) }

    /// Notes comment on the script; they never change it, even on Accept.
    var isNote: Bool {
        switch self {
        case .pacingNote, .payoffNote: true
        default: false
        }
    }

    /// For the presence pill: "Writer is outlining the intro…".
    var activity: String {
        switch self {
        case .outline: "outlining"
        case .nextBeat: "drafting the next beat of"
        case .alternateHooks: "writing three alternate hooks"
        case .tighten: "tightening a paragraph in"
        case .pacingNote: "reading the pacing of"
        case .payoffNote: "checking the payoff in"
        case .fixLine: "rewriting a flagged line in"
        case .matchStyle: "restyling"
        }
    }

    /// What the presence pill names after the activity. Nil when the
    /// activity already says it ("writing three alternate hooks").
    var presenceTarget: ContributionTarget? {
        self == .alternateHooks ? nil : target
    }

    /// Short name shown above a proposal.
    var label: String {
        switch self {
        case .outline: "Outline"
        case .nextBeat: "Next beat"
        case .alternateHooks: "Alternate hook"
        case .tighten: "Tightened paragraph"
        case .pacingNote: "Pacing note"
        case .payoffNote: "Payoff note"
        case .fixLine: "Line rewrite"
        case .matchStyle: "In your style"
        }
    }
}

/// What the Writer may read for one request. Taken from the editor as it
/// is right now, so drafts follow unsaved changes too.
nonisolated struct WriterContext: Hashable, Sendable {
    var title: String
    var brief: String
    var memory: [ChannelMemoryEntry]
    var hook: String
    var intro: String
    var body: String
    var outro: String

    init(script: Script, brief: String, memory: [ChannelMemoryEntry]) {
        title = script.title
        self.brief = brief
        self.memory = memory
        hook = script.hook
        intro = script.intro
        body = script.body
        outro = script.outro
    }

    func text(of section: ScriptSection) -> String {
        switch section {
        case .hook: hook
        case .intro: intro
        case .body: body
        case .outro: outro
        }
    }
}

nonisolated struct WriterRequest: Hashable, Sendable {
    var roomID: VideoRoom.ID
    var task: WriterTask
    var context: WriterContext
    /// Optional direction from the creator ("make it funnier").
    var note: String?
}

/// Builds the prompt for a request at a given size. Level 0 is the most
/// context; each level after it keeps less, so an engine can step down
/// until its token count fits.
nonisolated enum WriterPrompt {

    typealias Built = TeamPrompt

    static let levels = 0..<3

    private struct Limits {
        let memoryEntries: Int
        let memoryCharacters: Int
        let briefCharacters: Int
        let sectionCharacters: Int
    }

    private static func limits(for level: Int) -> Limits {
        switch level {
        case 0: Limits(memoryEntries: 8, memoryCharacters: 240, briefCharacters: 600, sectionCharacters: 1_600)
        case 1: Limits(memoryEntries: 4, memoryCharacters: 160, briefCharacters: 300, sectionCharacters: 800)
        default: Limits(memoryEntries: 2, memoryCharacters: 120, briefCharacters: 160, sectionCharacters: 360)
        }
    }

    /// The Writer's standing instructions. No tools: everything it may use
    /// is in the prompt, which keeps each request small and predictable.
    static let instructions = """
        You are the Writer on a YouTube creator's team in CreatorOS. You are an AI teammate, not a person. \
        You draft and tighten script lines so they sound like the creator.

        Rules:
        - You propose; the creator decides. Do exactly the one job asked.
        - Write in the creator's voice from the Channel Memory lines. Never do anything listed under Avoid.
        - Use only facts and numbers that appear in the prompt. Never invent a number, statistic, or result.
        - In evidence, quote the exact Channel Memory or Brief lines you relied on, one per item. \
        If you relied on none, leave evidence empty.
        - kind: recommendation for drafts and advice; hypothesis for a guess; \
        fact only for something the prompt states.
        - confidence: high only when the prompt directly supports it; exploratory when unsure.
        """

    static func build(_ request: WriterRequest, level: Int) -> Built {
        let limits = limits(for: level)
        let context = contextLines(for: request, limits: limits).joined(separator: "\n")
        var instruction = instruction(for: request.task)
        if let note = request.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            instruction += " The creator adds: \(clip(note, to: 200))"
        }
        // Examples from other scripts are for voice only. They stay out of
        // `context`, which TeamHonesty treats as the facts the Writer may
        // use, so a number copied from another video still counts as made up.
        if case .matchStyle(_, let examples) = request.task, !examples.isEmpty {
            let limit = StyleExamples.characterLimits[min(level, StyleExamples.characterLimits.count - 1)]
            let lines = examples.enumerated().map { index, example in
                "Example \(index + 1) of how the creator writes (another video, for voice only): \(clip(example, to: limit))"
            }
            return Built(context: context, prompt: "\(context)\n\n\(lines.joined(separator: "\n"))\n\nJob: \(instruction)")
        }
        return Built(context: context, prompt: "\(context)\n\nJob: \(instruction)")
    }

    // MARK: Context

    private static func contextLines(for request: WriterRequest, limits: Limits) -> [String] {
        let context = request.context
        var lines = ["Video: \(clip(context.title, to: 120))"]
        let brief = context.brief.trimmingCharacters(in: .whitespacesAndNewlines)
        lines.append("Brief: \(brief.isEmpty ? "(none yet)" : clip(brief, to: limits.briefCharacters))")
        lines.append(contentsOf: memoryLines(context.memory, limits: limits))

        switch request.task {
        case .outline(let section), .nextBeat(let section):
            lines.append(sectionLine(section, text: context.text(of: section), limit: limits.sectionCharacters, keepEnd: true))
        case .alternateHooks:
            lines.append(sectionLine(.hook, text: context.hook, limit: limits.sectionCharacters, keepEnd: false))
            // The intro's opening shows where the hook has to lead.
            lines.append(sectionLine(.intro, text: context.intro, limit: limits.sectionCharacters / 3, keepEnd: false))
        case .tighten(let section, let paragraph):
            lines.append("Paragraph from the \(section.title.lowercased()) (\(Script.wordCount(of: paragraph)) words): \(clip(paragraph, to: limits.sectionCharacters))")
        case .pacingNote(let section):
            let text = context.text(of: section)
            lines.append(sectionLine(section, text: text, limit: limits.sectionCharacters, keepEnd: false))
            lines.append(readAloudLine(section, text: text))
        case .payoffNote:
            lines.append(sectionLine(.hook, text: context.hook, limit: limits.sectionCharacters / 2, keepEnd: false))
            lines.append(sectionLine(.outro, text: context.outro, limit: limits.sectionCharacters / 2, keepEnd: false))
        case .fixLine(let section, let line, _):
            lines.append("Sentence from the \(section.title.lowercased()): \(clip(line, to: limits.sectionCharacters))")
        case .matchStyle(let section, _):
            lines.append(sectionLine(section, text: context.text(of: section), limit: limits.sectionCharacters, keepEnd: false))
        }
        return lines
    }

    /// Voice and Avoid first: they matter most for how a line sounds.
    private static func memoryLines(_ memory: [ChannelMemoryEntry], limits: Limits) -> [String] {
        let order: [MemoryCategory] = [.voice, .avoid, .audience, .format, .lesson]
        let ranked = memory.sorted {
            (order.firstIndex(of: $0.category) ?? order.count) < (order.firstIndex(of: $1.category) ?? order.count)
        }
        guard !ranked.isEmpty else { return ["Channel Memory: (empty)"] }
        return ranked.prefix(limits.memoryEntries).map {
            "Channel Memory (\($0.category.label)): \(clip($0.text, to: limits.memoryCharacters))"
        }
    }

    /// Word count computed here, in code, from the full text.
    private static func sectionLine(_ section: ScriptSection, text: String, limit: Int, keepEnd: Bool) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "\(section.title): (empty)" }
        let words = Script.wordCount(of: trimmed)
        let excerpt: String
        if trimmed.count <= limit {
            excerpt = trimmed
        } else if keepEnd {
            // Continuing a section needs where it ends, not where it starts.
            excerpt = "…" + String(trimmed.suffix(limit))
        } else {
            excerpt = String(trimmed.prefix(limit)) + "…"
        }
        return "\(section.title) (\(words) words): \(excerpt)"
    }

    /// The read-aloud estimate, computed in code so the note can cite it.
    private static func readAloudLine(_ section: ScriptSection, text: String) -> String {
        let words = Script.wordCount(of: text)
        let seconds = Int((Double(words) / 150 * 60).rounded())
        return "Estimate: the \(section.title.lowercased()) takes about \(seconds) seconds to read aloud at 150 words a minute."
    }

    // MARK: Instructions

    private static func instruction(for task: WriterTask) -> String {
        switch task {
        case .outline(let section):
            "Outline the \(section.title.lowercased()) as three to five short beats. " +
            "Put each beat on its own line starting with \"- \". \(section.prompt)"
        case .nextBeat(let section):
            "Write the next beat of the \(section.title.lowercased()): one to three sentences " +
            "that continue from where the text ends. Don't repeat what's already there. " +
            "If it's empty, write its first beat."
        case .alternateHooks:
            "Write three different hooks for this video, each one or two sentences, each taking a different angle. " +
            "They replace the current hook, so don't copy it."
        case .tighten:
            "Tighten the paragraph: keep its meaning and voice, cut filler, and make it noticeably shorter. " +
            "Reply with only the rewritten paragraph."
        case .pacingNote(let section):
            "Leave a short margin note on the pacing of the \(section.title.lowercased()): " +
            "where it drags or rushes, and one specific fix. Under 50 words."
        case .payoffNote:
            "Leave a short margin note: does the outro pay off what the hook promised? " +
            "Say yes or no, why, and one specific fix if not. Under 50 words."
        case .fixLine(_, _, let issue):
            "Rewrite the sentence so it sounds specific and like the creator, not generic: \(issue). " +
            "Keep its meaning. Reply with only the new sentence."
        case .matchStyle(let section, _):
            "Rewrite the \(section.title.lowercased()) so it sounds like the creator's examples: " +
            "the same sentence length, tone, and way of talking to the viewer. " +
            "Keep every point it makes and add nothing new. Reply with only the rewritten \(section.title.lowercased())."
        }
    }

    private static func clip(_ text: String, to limit: Int) -> String {
        text.count <= limit ? text : String(text.prefix(limit)) + "…"
    }
}
