//
//  ResearchTask.swift
//  CreatorOS
//
//  What the Researcher does, and the small prompt for each job. It works
//  only from what the app hands it: the idea, Channel Memory, the creator's
//  published titles (listPastTitles) and the room's research notes. It never
//  browses the web or opens a link; a link is just text to it.
//
//  No FoundationModels dependency: the mock engine uses this too.
//

import Foundation

nonisolated enum ResearchTask: Hashable, Sendable {
    /// The room's first brief: angle, the viewer's question, what's already
    /// covered, talking points and open questions.
    case brief
    /// A short summary of the room's research notes.
    case summarizeNotes

    var target: ContributionTarget {
        switch self {
        case .brief: .brief
        case .summarizeNotes: .researchNotes
        }
    }

    /// For the presence pill: "Researcher is drafting the brief…".
    var activity: String {
        switch self {
        case .brief: "drafting"
        case .summarizeNotes: "summarizing"
        }
    }
}

/// Everything the Researcher may read for one request, gathered by code.
nonisolated struct ResearchContext: Hashable, Sendable {
    var ideaTitle: String
    var ideaNotes: String
    var memory: [ChannelMemoryEntry]
    /// Published titles, newest first, from the same source as the
    /// listPastTitles tool.
    var pastTitles: [String]
    var notes: [ResearchNote]
}

nonisolated struct ResearchRequest: Hashable, Sendable {
    var roomID: VideoRoom.ID
    var task: ResearchTask
    var context: ResearchContext
}

/// A brief's parts. The model fills them in; code checks them and writes
/// the text the creator sees.
nonisolated struct BriefParts: Hashable, Sendable {
    var angle: String
    var viewerQuestion: String
    /// Past titles the model linked to this idea. Only titles that really
    /// are in `pastTitles` survive (see `verifiedTitles`).
    var alreadyCovered: [String]
    var talkingPoints: [String]
    var openQuestions: [String]

    /// Keeps only titles that are really among the creator's published
    /// videos, so the brief can't cite a video that doesn't exist.
    static func verifiedTitles(_ picked: [String], from pastTitles: [String]) -> [String] {
        var seen = Set<String>()
        return picked.compactMap { title in
            let wanted = TeamHonesty.normalized(title.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”")))
            guard let match = pastTitles.first(where: { TeamHonesty.normalized($0) == wanted }),
                  seen.insert(match).inserted
            else { return nil }
            return match
        }
    }

    /// The brief as the creator reads it, and as the Writer gets it.
    /// `hasPastTitles` decides the honest wording when nothing matched.
    func body(hasPastTitles: Bool) -> String {
        var parts: [String] = []
        if !angle.isEmpty { parts.append("Angle: \(angle)") }
        if !viewerQuestion.isEmpty { parts.append("Viewer's question: \(viewerQuestion)") }

        if alreadyCovered.isEmpty {
            parts.append(hasPastTitles
                ? "Already covered: none of your published titles look like this one."
                : "Already covered: nothing published yet to compare with.")
        } else {
            parts.append("Already covered:\n" + alreadyCovered.map { "- \($0)" }.joined(separator: "\n"))
        }
        if !talkingPoints.isEmpty {
            parts.append("Talking points:\n" + talkingPoints.map { "- \($0)" }.joined(separator: "\n"))
        }
        if !openQuestions.isEmpty {
            parts.append("Open questions for you:\n" + openQuestions.map { "- \($0)" }.joined(separator: "\n"))
        }
        return parts.joined(separator: "\n\n")
    }

    /// Trims whitespace and drops empty items.
    func cleaned() -> BriefParts {
        func clean(_ items: [String]) -> [String] {
            items.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        return BriefParts(
            angle: angle.trimmingCharacters(in: .whitespacesAndNewlines),
            viewerQuestion: viewerQuestion.trimmingCharacters(in: .whitespacesAndNewlines),
            alreadyCovered: clean(alreadyCovered),
            talkingPoints: clean(talkingPoints),
            openQuestions: clean(openQuestions)
        )
    }
}

nonisolated enum ResearchPrompt {

    static let levels = 0..<3

    private struct Limits {
        let memoryEntries: Int
        let pastTitles: Int
        let notes: Int
        let noteCharacters: Int
        let ideaNotesCharacters: Int
    }

    private static func limits(for level: Int) -> Limits {
        switch level {
        case 0: Limits(memoryEntries: 6, pastTitles: 15, notes: 6, noteCharacters: 600, ideaNotesCharacters: 600)
        case 1: Limits(memoryEntries: 3, pastTitles: 8, notes: 4, noteCharacters: 300, ideaNotesCharacters: 300)
        default: Limits(memoryEntries: 2, pastTitles: 4, notes: 2, noteCharacters: 160, ideaNotesCharacters: 160)
        }
    }

    static let instructions = """
        You are the Researcher on a YouTube creator's team in CreatorOS. You are an AI teammate, not a person. \
        You turn an idea into a clear brief and make sense of what the creator has saved.

        Rules:
        - You can't browse the web, search, or open links. Use only the text in the prompt. \
        If a research note is only a link, say the creator would need to paste what's in it.
        - Use only facts and numbers that appear in the prompt. Never invent a number, a statistic, a source, or a past video.
        - For past videos, copy titles exactly from the Published title lines, or list none.
        - In evidence, quote the exact prompt lines you relied on, one per item. If none, leave evidence empty.
        - kind: recommendation for a suggested brief or angle; pattern for a trend across the prompt; \
        hypothesis for a guess; fact only for something the prompt states.
        - confidence: high only when the prompt directly supports it; exploratory when unsure.
        """

    static func build(_ request: ResearchRequest, level: Int) -> TeamPrompt {
        let limits = limits(for: level)
        let context = contextLines(request, limits: limits).joined(separator: "\n")
        return TeamPrompt(context: context, prompt: "\(context)\n\nJob: \(instruction(for: request.task))")
    }

    private static func contextLines(_ request: ResearchRequest, limits: Limits) -> [String] {
        let context = request.context
        var lines = ["Video idea: \(clip(context.ideaTitle, to: 160))"]
        let ideaNotes = context.ideaNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        lines.append("Idea notes: \(ideaNotes.isEmpty ? "(none)" : clip(ideaNotes, to: limits.ideaNotesCharacters))")

        // Who it's for and how videos are built matter most for a brief.
        let order: [MemoryCategory] = [.audience, .format, .avoid, .lesson, .voice]
        let memory = context.memory.sorted {
            (order.firstIndex(of: $0.category) ?? order.count) < (order.firstIndex(of: $1.category) ?? order.count)
        }
        if memory.isEmpty {
            lines.append("Channel Memory: (empty)")
        } else {
            lines.append(contentsOf: memory.prefix(limits.memoryEntries).map {
                "Channel Memory (\($0.category.label)): \(clip($0.text, to: 200))"
            })
        }

        if request.task == .brief {
            if context.pastTitles.isEmpty {
                lines.append("Published titles: none yet.")
            } else {
                lines.append(contentsOf: context.pastTitles.prefix(limits.pastTitles).map { "Published title: \($0)" })
            }
        }

        if context.notes.isEmpty {
            lines.append("Research notes: none.")
        } else {
            for (index, note) in context.notes.prefix(limits.notes).enumerated() {
                let text = note.text.trimmingCharacters(in: .whitespacesAndNewlines)
                var line = "Research note \(index + 1): \(text.isEmpty ? "(no text, link only)" : clip(text, to: limits.noteCharacters))"
                if let link = note.link { line += " Link (not opened): \(link.absoluteString)" }
                lines.append(line)
            }
        }
        return lines
    }

    private static func instruction(for task: ResearchTask) -> String {
        switch task {
        case .brief:
            "Draft a brief for this video: the angle, the one question a viewer has, which published titles " +
            "already cover similar ground (exact titles only, or none), three to five talking points, " +
            "and one to three open questions only the creator can answer."
        case .summarizeNotes:
            "Summarize the research notes for this video in two to four short sentences: what each one adds. " +
            "Say plainly when a note is only a link you couldn't open."
        }
    }

    private static func clip(_ text: String, to limit: Int) -> String {
        text.count <= limit ? text : String(text.prefix(limit)) + "…"
    }
}
