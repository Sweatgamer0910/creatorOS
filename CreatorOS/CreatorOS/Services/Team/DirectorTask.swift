//
//  DirectorTask.swift
//  CreatorOS
//
//  The Director's world: shots (A-roll, B-roll, screen recordings) for each
//  beat of the final script, the small prompt for one section's shots, and
//  the filming checklist. The checklist is rules-based code that works on
//  every device; only shot suggestions need the on-device model.
//
//  No FoundationModels dependency: the mock engine uses this too.
//

import Foundation

// MARK: - Shots

nonisolated enum ShotKind: String, CaseIterable, Hashable, Sendable {
    case aRoll = "A-roll"
    case bRoll = "B-roll"
    case screenRecording = "Screen recording"
    /// A line that doesn't name a kind (older shot lists, or typed freely).
    case other = ""

    var systemImage: String {
        switch self {
        case .aRoll: "person.crop.rectangle"
        case .bRoll: "film"
        case .screenRecording: "record.circle"
        case .other: "camera"
        }
    }

    var accessibilityName: String {
        self == .other ? "Shot" : rawValue
    }
}

/// One line of a room's shot list. Stored as plain text, so the creator can
/// edit it freely: "Body 2 · B-roll: calendar with crossed-off days".
nonisolated struct Shot: Hashable, Sendable {
    /// Which beat it belongs to ("Hook", "Body 2"), when known.
    var beat: String?
    var kind: ShotKind
    var description: String

    private static let beatSeparator = " · "

    init(beat: String?, kind: ShotKind, description: String) {
        self.beat = beat
        self.kind = kind
        self.description = description
    }

    init(parsing line: String) {
        var rest = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = rest.range(of: Self.beatSeparator) {
            beat = String(rest[..<range.lowerBound])
            rest = String(rest[range.upperBound...])
        } else {
            beat = nil
        }
        for kind in ShotKind.allCases where kind != .other {
            let prefix = kind.rawValue.lowercased() + ":"
            if rest.lowercased().hasPrefix(prefix) {
                self.kind = kind
                description = rest.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
                return
            }
        }
        kind = .other
        description = rest
    }

    var line: String {
        let body = kind == .other ? description : "\(kind.rawValue): \(description)"
        return beat.map { "\($0)\(Self.beatSeparator)\(body)" } ?? body
    }
}

/// The beats of one script section: its paragraphs, numbered by code.
nonisolated struct ScriptBeat: Hashable, Sendable {
    /// "Hook" for a one-beat section, otherwise "Body 2".
    let label: String
    let text: String

    static func beats(of section: ScriptSection, in script: Script) -> [ScriptBeat] {
        let paragraphs = script[keyPath: section.text]
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if paragraphs.count == 1 {
            return [ScriptBeat(label: section.title, text: paragraphs[0])]
        }
        return paragraphs.enumerated().map { index, text in
            ScriptBeat(label: "\(section.title) \(index + 1)", text: text)
        }
    }
}

// MARK: - Requests

nonisolated struct DirectorContext: Hashable, Sendable {
    var title: String
    var brief: String
    var memory: [ChannelMemoryEntry]
    var section: ScriptSection
    var beats: [ScriptBeat]
}

nonisolated struct DirectorRequest: Hashable, Sendable {
    var roomID: VideoRoom.ID
    var context: DirectorContext
}

nonisolated enum DirectorPrompt {

    static let levels = 0..<3
    /// The most beats in one request; longer sections are split by the
    /// desk before they get here.
    static let maxBeats = 8

    private static func beatCharacters(for level: Int) -> Int {
        switch level {
        case 0: 500
        case 1: 260
        default: 140
        }
    }

    static let instructions = """
        You are the Director on a YouTube creator's team in CreatorOS. You are an AI teammate, not a person. \
        You plan shots that show instead of tell.

        Rules:
        - For each beat, suggest one to three shots: A-roll (the creator on camera), \
        B-roll (cutaways that show what's being said), or a screen recording.
        - Keep each shot to one short line a person can film with a phone and what they already have.
        - Use the beat number exactly as given. Never invent a number, a location, or gear the prompt doesn't mention.
        - Never use anything listed under Avoid in Channel Memory.
        - In evidence, quote the exact prompt lines you relied on, one per item. If none, leave evidence empty.
        - kind: recommendation for suggested shots. confidence: high only when the script directly calls for it; \
        exploratory when unsure.
        """

    static func build(_ request: DirectorRequest, level: Int) -> TeamPrompt {
        let limit = beatCharacters(for: level)
        let context = request.context
        var lines = ["Video: \(context.title)"]
        let brief = context.brief.trimmingCharacters(in: .whitespacesAndNewlines)
        if !brief.isEmpty { lines.append("Brief: \(clip(brief, to: limit))") }
        let wanted: Set<MemoryCategory> = [.format, .avoid]
        lines.append(contentsOf: context.memory.filter { wanted.contains($0.category) }.prefix(level == 0 ? 3 : 1).map {
            "Channel Memory (\($0.category.label)): \(clip($0.text, to: 160))"
        })
        lines.append("Section: \(context.section.title)")
        for (index, beat) in context.beats.prefix(maxBeats).enumerated() {
            lines.append("Beat \(index + 1) (\(beat.label)): \(clip(beat.text, to: limit))")
        }
        let contextText = lines.joined(separator: "\n")
        return TeamPrompt(
            context: contextText,
            prompt: "\(contextText)\n\nJob: Plan the shots for each beat of the \(context.section.title.lowercased())."
        )
    }

    private static func clip(_ text: String, to limit: Int) -> String {
        text.count <= limit ? text : String(text.prefix(limit)) + "…"
    }
}

/// Turns the model's shots into shot-list lines, keeping only beats that
/// exist (a made-up beat number is dropped, not guessed at).
nonisolated enum DirectorText {
    static func lines(
        for shots: [(beat: Int, kind: ShotKind, description: String)],
        beats: [ScriptBeat]
    ) -> [String] {
        shots.compactMap { shot in
            let description = shot.description.trimmingCharacters(in: .whitespacesAndNewlines)
            guard beats.indices.contains(shot.beat - 1), !description.isEmpty else { return nil }
            return Shot(beat: beats[shot.beat - 1].label, kind: shot.kind, description: description).line
        }
    }
}

// MARK: - Filming checklist

/// The filming checklist, from rules alone: what the script and shot list
/// contain decides what's on it. No model, so it works on every device.
nonisolated enum FilmingChecklist {

    static func items(script: Script?, shotLines: [String]) -> [String] {
        let shots = shotLines.map(Shot.init(parsing:))
        let count = { (kind: ShotKind) in shots.filter { $0.kind == kind }.count }
        var items = [
            "Charge the camera, phone and mic",
            "Clear enough storage for the whole shoot",
            "Wipe the lens",
            "Record a short sound check and play it back",
        ]

        if let script {
            let unfinished = ScriptSection.allCases.filter {
                !script[keyPath: $0.isComplete] && !script[keyPath: $0.text].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            if !unfinished.isEmpty {
                let names = unfinished.map(\.title).formatted(.list(type: .and))
                items.append("Decide if \(names) \(unfinished.count == 1 ? "is" : "are") final (not marked complete)")
            }
            if script.totalWordCount > 0 {
                items.append("Read the script aloud once (\(script.readTimeLabel.lowercased()), an estimate)")
            }
        }

        let aRoll = count(.aRoll)
        if aRoll > 0 || shots.isEmpty {
            items.append("Set up the main shot: framing, light from the front, background tidy")
            items.append("Mark where you stand or sit so takes match")
        }
        let bRoll = count(.bRoll)
        if bRoll > 0 {
            items.append("Film B-roll: \(bRoll) \(bRoll == 1 ? "shot" : "shots") on the list")
        }
        let screen = count(.screenRecording)
        if screen > 0 {
            items.append("Turn on Do Not Disturb before screen recording")
            items.append("Close personal tabs, notifications and anything private")
            items.append("Screen recordings: \(screen) on the list")
        }
        items.append("Back up the footage before you delete anything")
        return items
    }
}
