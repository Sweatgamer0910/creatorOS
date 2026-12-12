//
//  TeamTools.swift
//  CreatorOS
//
//  What a teammate can look at while drafting. Every tool is read-only by
//  construction: tools get TeamReadOnlyData, which only exposes reads, so
//  no tool can create, change or delete anything (CLAUDE.md, "The team").
//
//  Tools hand the model text that code has already computed (word counts,
//  stages, dates). The model phrases; it never does the math.
//
//  Outputs are kept short because the on-device context window is small.
//

import Foundation
import FoundationModels

/// The read-only slice of CreatorAPI the team may use.
nonisolated struct TeamReadOnlyData: Sendable {
    private let api: any CreatorAPI

    init(api: any CreatorAPI) {
        self.api = api
    }

    func memory() async throws -> [ChannelMemoryEntry] { try await api.listMemory() }
    func room(id: VideoRoom.ID) async throws -> VideoRoom? {
        try await api.listRooms().first { $0.id == id }
    }
    func script(id: Script.ID) async throws -> Script { try await api.getScript(id: id) }
    func pipeline() async throws -> [ContentItem] { try await api.listPipeline() }

    /// Published titles, newest first. The one source for listPastTitles
    /// and the Researcher's brief.
    func pastTitles(limit: Int) async throws -> [String] {
        try await pipeline()
            .filter { $0.status == .published }
            .sorted { ($0.dueDate ?? .distantPast) > ($1.dueDate ?? .distantPast) }
            .prefix(max(1, min(limit, 20)))
            .map(\.title)
    }
}

/// Everything the tools returned during one draft, so code can check that
/// the teammate's evidence and numbers really came from somewhere.
actor ToolLedger {
    private var outputs: [String] = []

    func record(_ output: String) -> String {
        outputs.append(output)
        return output
    }

    var text: String { outputs.joined(separator: "\n") }
}

private nonisolated enum ToolLimits {
    static let memoryEntries = 20
    static let sectionCharacters = 1_200
}

// MARK: - readChannelMemory

@available(iOS 26, *)
nonisolated struct ReadChannelMemoryTool: Tool {
    let name = "readChannelMemory"
    let description = "Reads what the creator has told the team about their channel: voice, audience, format, lessons and things to avoid."

    let data: TeamReadOnlyData
    let ledger: ToolLedger

    @Generable
    struct Arguments {
        @Guide(description: "Only entries of this kind, or all of them if omitted.")
        var category: MemoryCategoryChoice?
    }

    @Generable
    enum MemoryCategoryChoice {
        case voice, audience, format, lesson, avoid
    }

    func call(arguments: Arguments) async throws -> String {
        let wanted = arguments.category.map { "\($0)" }
        let entries = try await data.memory()
            .filter { wanted == nil || $0.category.rawValue == wanted }
            .prefix(ToolLimits.memoryEntries)
        guard !entries.isEmpty else {
            return await ledger.record("Channel Memory is empty.")
        }
        let lines = entries.map { "Channel Memory (\($0.category.label)): \($0.text)" }
        return await ledger.record(lines.joined(separator: "\n"))
    }
}

// MARK: - readRoom

@available(iOS 26, *)
nonisolated struct ReadRoomTool: Tool {
    let name = "readRoom"
    let description = "Reads this video's room: title, stage, brief, title options and shot list."

    let data: TeamReadOnlyData
    let ledger: ToolLedger
    let roomID: VideoRoom.ID

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        guard let room = try await data.room(id: roomID) else {
            return await ledger.record("The room no longer exists.")
        }
        var lines = [
            "Title: \(room.title)",
            "Stage: \(room.stage.label)",
            "Brief: \(room.brief.isEmpty ? "(empty)" : room.brief)",
        ]
        lines.append(contentsOf: room.titleOptions.map { "Title option: \($0)" })
        lines.append(contentsOf: room.shotList.map { "Shot: \($0)" })
        return await ledger.record(lines.joined(separator: "\n"))
    }
}

// MARK: - readScriptSection

@available(iOS 26, *)
nonisolated struct ReadScriptSectionTool: Tool {
    let name = "readScriptSection"
    let description = "Reads one section of this video's script, with its word count."

    let data: TeamReadOnlyData
    let ledger: ToolLedger
    let roomID: VideoRoom.ID

    @Generable
    struct Arguments {
        @Guide(description: "Which part of the script to read.")
        var section: SectionChoice
    }

    @Generable
    enum SectionChoice {
        case hook, intro, body, outro
    }

    func call(arguments: Arguments) async throws -> String {
        guard let section = ScriptSection(rawValue: "\(arguments.section)") else {
            return await ledger.record("Unknown section.")
        }
        guard let scriptID = try await data.room(id: roomID)?.scriptID else {
            return await ledger.record("This video has no script yet.")
        }
        let script = try await data.script(id: scriptID)
        let text = script[keyPath: section.text]
        guard !text.isEmpty else {
            return await ledger.record("\(section.title): empty (0 words).")
        }
        // Counted in code, never by the model.
        let words = text.split(whereSeparator: \.isWhitespace).count
        let excerpt = text.count > ToolLimits.sectionCharacters
            ? String(text.prefix(ToolLimits.sectionCharacters)) + "…"
            : text
        return await ledger.record("\(section.title) (\(words) words): \(excerpt)")
    }
}

// MARK: - listPastTitles

@available(iOS 26, *)
nonisolated struct ListPastTitlesTool: Tool {
    let name = "listPastTitles"
    let description = "Lists titles of the creator's published videos, newest first."

    let data: TeamReadOnlyData
    let ledger: ToolLedger

    @Generable
    struct Arguments {
        @Guide(description: "How many titles to return.", .range(1...20))
        var limit: Int
    }

    func call(arguments: Arguments) async throws -> String {
        let titles = try await data.pastTitles(limit: arguments.limit)
        guard !titles.isEmpty else {
            return await ledger.record("No published videos in the pipeline yet.")
        }
        return await ledger.record(titles.map { "Published: \($0)" }.joined(separator: "\n"))
    }
}
