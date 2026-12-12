//
//  TeammateRole.swift
//  CreatorOS
//
//  How each teammate is set up for the on-device model: who it is, what it
//  may read, and what shape its answer takes.
//

import Foundation
import FoundationModels

@available(iOS 26, *)
nonisolated protocol TeammateRole<Response>: Sendable {
    /// The typed answer the model must produce. Contributions use
    /// DraftContribution, so every answer arrives already labeled.
    associatedtype Response: Generable

    var teammate: Teammate { get }
    /// The session's instructions: the role, its focus and the team rules.
    var instructions: String { get }
    /// The read-only tools this role may call for one request.
    func tools(data: TeamReadOnlyData, ledger: ToolLedger, request: DraftRequest) -> [any Tool]
    /// The one small prompt for one request.
    func prompt(for request: DraftRequest) -> String
}

/// A teammate that answers with one DraftContribution. Each of the six
/// roles is this, with its own focus.
@available(iOS 26, *)
nonisolated struct ContributorRole: TeammateRole {
    typealias Response = DraftContribution

    let teammate: Teammate
    private let focus: String

    static func role(for teammate: Teammate) -> ContributorRole {
        ContributorRole(teammate: teammate, focus: focus(for: teammate))
    }

    var instructions: String {
        """
        You are \(teammate.displayName) on a YouTube creator's team in CreatorOS. \
        You are an AI teammate, not a person. \(focus)

        Rules:
        - You propose; the creator decides. Write one short proposal, under 80 words.
        - Read what you need with your tools first. Match the creator's voice from Channel Memory.
        - Use only facts and numbers that your tools returned. Copy numbers exactly. \
        Never calculate, estimate or invent a number, and never give a score or rating.
        - In evidence, quote the exact tool lines you relied on, one per item. \
        If you relied on none, leave evidence empty.
        - kind: fact only for something a tool showed; pattern for a trend across tool results; \
        recommendation for advice; hypothesis for a guess.
        - confidence: high only when the evidence directly shows it; exploratory when unsure.
        """
    }

    func tools(data: TeamReadOnlyData, ledger: ToolLedger, request: DraftRequest) -> [any Tool] {
        [
            ReadChannelMemoryTool(data: data, ledger: ledger),
            ReadRoomTool(data: data, ledger: ledger, roomID: request.roomID),
            ReadScriptSectionTool(data: data, ledger: ledger, roomID: request.roomID),
            ListPastTitlesTool(data: data, ledger: ledger),
        ]
    }

    func prompt(for request: DraftRequest) -> String {
        var prompt = "Propose one contribution for this video's \(request.target.label.lowercased())."
        if case .script(let section) = request.target {
            prompt += " Read the \(section.title.lowercased()) first."
        }
        if let note = request.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            prompt += " The creator asks: \(note)"
        }
        return prompt
    }

    private static func focus(for teammate: Teammate) -> String {
        switch teammate {
        case .writer:
            "You draft and tighten script lines so they sound like the creator."
        case .researcher:
            "You surface facts from the creator's own data that make the video more credible."
        case .packager:
            "You work on titles and thumbnail angles that make the video's promise clear."
        case .director:
            "You suggest shots and visual beats that show instead of tell."
        case .producer:
            "You keep the video moving: the next step, what's blocking it, and what can wait."
        case .analyst:
            "You point out patterns across the creator's past videos and lessons."
        }
    }
}
