//
//  Models.swift
//  CreatorOS
//
//  Native mirrors of the web app's data (prisma/schema.prisma) and its
//  insight vocabulary (src/lib/growth-coach/types.ts,
//  src/lib/health-score/types.ts). Field names match the JSON the backend
//  will send, so these decode directly once /api/v1 exists (see CLAUDE.md).
//

import SwiftUI

// MARK: - Insight vocabulary

nonisolated enum InsightKind: String, Codable, CaseIterable, Sendable {
    case fact, pattern, recommendation, hypothesis

    var label: String {
        switch self {
        case .fact: "Fact"
        case .pattern: "Pattern"
        case .recommendation: "Recommendation"
        case .hypothesis: "Hypothesis"
        }
    }

    @MainActor var tint: Color {
        switch self {
        case .fact: Theme.Palette.text
        case .pattern: Theme.Palette.teal
        case .recommendation: Theme.Palette.accent
        case .hypothesis: Theme.Palette.textMuted
        }
    }
}

nonisolated enum InsightConfidence: String, Codable, CaseIterable, Sendable {
    case high, medium, exploratory

    var label: String {
        switch self {
        case .high: "High"
        case .medium: "Medium"
        case .exploratory: "Exploratory"
        }
    }
}

/// CoachInsight in src/lib/growth-coach/types.ts.
nonisolated struct CoachInsight: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let type: InsightKind
    let confidence: InsightConfidence
    let message: String
    var evidence: String?
    /// Real daily series behind a trend claim. Never synthetic.
    var trendData: [Double]?
}

/// HealthScore in src/lib/health-score/types.ts.
nonisolated struct HealthScore: Codable, Hashable, Sendable {
    nonisolated enum Label: String, Codable, Sendable {
        case excellent = "Excellent"
        case good = "Good"
        case needsAttention = "Needs Attention"
        case atRisk = "At Risk"
        case insufficientData = "Insufficient Data"
    }

    let score: Int
    let label: Label
    let summary: String
    let type: InsightKind
    let confidence: InsightConfidence
}

// MARK: - Workspace content

nonisolated struct Idea: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var notes: String?
    var seriesId: String?
    var episodeNumber: Int?
    let createdAt: Date
    var updatedAt: Date
}

nonisolated struct Series: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var description: String?
    var cadence: String?
}

/// Script Studio's four-section script.
nonisolated struct Script: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var hook: String
    var intro: String
    var body: String
    var outro: String
    var hookComplete: Bool
    var introComplete: Bool
    var bodyComplete: Bool
    var outroComplete: Bool
    var ideaId: String?
    var updatedAt: Date

    /// A script with nothing written yet, as POST /scripts makes it.
    static func empty(id: String, title: String, ideaId: String?, updatedAt: Date = .now) -> Script {
        Script(
            id: id, title: title, hook: "", intro: "", body: "", outro: "",
            hookComplete: false, introComplete: false, bodyComplete: false, outroComplete: false,
            ideaId: ideaId, updatedAt: updatedAt
        )
    }

    /// Whether anything has been written or marked complete (a new script
    /// has neither).
    var hasWriting: Bool {
        !(hook + intro + body + outro).isEmpty || hookComplete || introComplete || bodyComplete || outroComplete
    }

    /// The same script under another id (a local id the server replaced).
    func withID(_ newID: String) -> Script {
        Script(
            id: newID, title: title, hook: hook, intro: intro, body: body, outro: outro,
            hookComplete: hookComplete, introComplete: introComplete,
            bodyComplete: bodyComplete, outroComplete: outroComplete,
            ideaId: ideaId, updatedAt: updatedAt
        )
    }

    /// ~150 words per minute, always presented as an estimate.
    var estimatedReadMinutes: Double {
        let words = [hook, intro, body, outro]
            .joined(separator: " ")
            .split(whereSeparator: \.isWhitespace)
        return Double(words.count) / 150
    }
}

/// The four parts of every script, in reading order.
nonisolated enum ScriptSection: String, CaseIterable, Identifiable, Codable, Sendable {
    case hook, intro, body, outro

    var id: Self { self }

    var title: String {
        switch self {
        case .hook: "Hook"
        case .intro: "Intro"
        case .body: "Body"
        case .outro: "Outro"
        }
    }

    /// Placeholder that teaches what the section is for.
    var prompt: String {
        switch self {
        case .hook: "The first few seconds. Why should they keep watching?"
        case .intro: "Set up the promise of the video."
        case .body: "The main content, point by point."
        case .outro: "Wrap up and tell them what to do next."
        }
    }

    var text: WritableKeyPath<Script, String> {
        switch self {
        case .hook: \.hook
        case .intro: \.intro
        case .body: \.body
        case .outro: \.outro
        }
    }

    var isComplete: WritableKeyPath<Script, Bool> {
        switch self {
        case .hook: \.hookComplete
        case .intro: \.introComplete
        case .body: \.bodyComplete
        case .outro: \.outroComplete
        }
    }
}

/// src/lib/pipeline/stages.ts. Single source of truth for stage order.
nonisolated enum PipelineStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case idea, scripted, filming, editing, published

    var id: String { rawValue }

    var label: String {
        switch self {
        case .idea: "Idea"
        case .scripted: "Scripted"
        case .filming: "Filming"
        case .editing: "Editing"
        case .published: "Published"
        }
    }
}

/// A pipeline (Kanban) card. `ContentItem` in the schema.
nonisolated struct ContentItem: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var status: PipelineStatus
    var dueDate: Date?
    var ideaId: String?
    var scriptId: String?
    /// The server's last change, for last-write-wins sync. Nil on cards
    /// that haven't come from the server.
    var updatedAt: Date?
}

/// Fields for a new idea. The server assigns the id and timestamps.
nonisolated struct NewIdea: Codable, Hashable, Sendable {
    var title: String
    var notes: String?
    var seriesId: String?
    var episodeNumber: Int?
}

// MARK: - The team

/// The six AI teammates. Named by role only: no human names, faces or
/// avatars, and never presented as a person (CLAUDE.md, "The team").
nonisolated enum Teammate: String, Codable, CaseIterable, Identifiable, Sendable {
    case writer, researcher, packager, director, producer, analyst

    var id: Self { self }

    /// "the Writer", for running text ("the Writer suggests…").
    var displayName: String { "the \(roleName)" }

    /// "Writer", for labels and presence pills ("Writer is drafting…").
    var roleName: String {
        switch self {
        case .writer: "Writer"
        case .researcher: "Researcher"
        case .packager: "Packager"
        case .director: "Director"
        case .producer: "Producer"
        case .analyst: "Analyst"
        }
    }

    var systemImage: String {
        switch self {
        case .writer: "pencil.line"
        case .researcher: "magnifyingglass"
        case .packager: "textformat.size"
        case .director: "video"
        case .producer: "checklist"
        case .analyst: "chart.xyaxis.line"
        }
    }

    @MainActor var tint: Color {
        switch self {
        case .writer: Theme.Palette.Team.writer
        case .researcher: Theme.Palette.Team.researcher
        case .packager: Theme.Palette.Team.packager
        case .director: Theme.Palette.Team.director
        case .producer: Theme.Palette.Team.producer
        case .analyst: Theme.Palette.Team.analyst
        }
    }
}

/// One video's shared space: the brief, packaging and shot list the creator
/// and the team work on together. Links to the idea, script and pipeline
/// card for the same video when they exist.
nonisolated struct VideoRoom: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var stage: PipelineStatus
    var ideaID: Idea.ID?
    var scriptID: Script.ID?
    var contentItemID: ContentItem.ID?
    /// What the video promises, who it's for, and the angle.
    var brief: String
    /// Candidate titles, the creator's pick first.
    var titleOptions: [String]
    /// Shots to film, in order.
    var shotList: [String]
    let createdAt: Date
    var updatedAt: Date
    /// Links and text the creator saved for this video (from the share
    /// sheet). The Researcher reads them; it never opens the links.
    var researchNotes: [ResearchNote] = []
    /// The accepted thumbnail brief (text only: subject, emotion, words,
    /// colors). Empty until the creator accepts one.
    var thumbnailBrief: String = ""
    /// What to do before and during the shoot. Rules-based (never AI) and
    /// editable; empty until the creator first changes it.
    var filmingChecklist: [ChecklistItem] = []

    /// JSON uses the schema's `ideaId` spelling, like `Idea` and `ContentItem`.
    enum CodingKeys: String, CodingKey {
        case id, title, stage, brief, titleOptions, shotList, createdAt, updatedAt, researchNotes, thumbnailBrief, filmingChecklist
        case ideaID = "ideaId"
        case scriptID = "scriptId"
        case contentItemID = "contentItemId"
    }
}

/// Decoding lives in an extension so the memberwise initializer stays.
/// `researchNotes`, `thumbnailBrief` and `filmingChecklist` are optional in
/// JSON: older rooms don't have them.
nonisolated extension VideoRoom {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(String.self, forKey: .id),
            title: try c.decode(String.self, forKey: .title),
            stage: try c.decode(PipelineStatus.self, forKey: .stage),
            ideaID: try c.decodeIfPresent(String.self, forKey: .ideaID),
            scriptID: try c.decodeIfPresent(String.self, forKey: .scriptID),
            contentItemID: try c.decodeIfPresent(String.self, forKey: .contentItemID),
            brief: try c.decodeIfPresent(String.self, forKey: .brief) ?? "",
            titleOptions: try c.decodeIfPresent([String].self, forKey: .titleOptions) ?? [],
            shotList: try c.decodeIfPresent([String].self, forKey: .shotList) ?? [],
            createdAt: try c.decode(Date.self, forKey: .createdAt),
            updatedAt: try c.decode(Date.self, forKey: .updatedAt),
            researchNotes: try c.decodeIfPresent([ResearchNote].self, forKey: .researchNotes) ?? [],
            thumbnailBrief: try c.decodeIfPresent(String.self, forKey: .thumbnailBrief) ?? "",
            filmingChecklist: try c.decodeIfPresent([ChecklistItem].self, forKey: .filmingChecklist) ?? []
        )
    }
}

/// One line of a room's filming checklist.
nonisolated struct ChecklistItem: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var text: String
    var isDone: Bool

    init(id: String = UUID().uuidString, text: String, isDone: Bool = false) {
        self.id = id
        self.text = text
        self.isDone = isDone
    }
}

/// Something the creator saved for a video: shared text, a link, or both.
nonisolated struct ResearchNote: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var text: String
    var link: URL?
    let addedAt: Date

    init(id: String = UUID().uuidString, text: String, link: URL? = nil, addedAt: Date = .now) {
        self.id = id
        self.text = text
        self.link = link
        self.addedAt = addedAt
    }
}

/// One teammate passing finished work to another, shown in the room's
/// activity ("Researcher finished the brief and handed it to the Writer").
/// Posted by code when the creator accepts something, never by the model.
nonisolated struct Handoff: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let roomID: VideoRoom.ID
    let from: Teammate
    let to: Teammate
    /// What was handed over.
    let target: ContributionTarget
    let createdAt: Date

    var summary: String {
        "\(from.roleName) finished the \(target.label.lowercased()) and handed it to \(to.displayName)"
    }

    enum CodingKeys: String, CodingKey {
        case id, from, to, target, createdAt
        case roomID = "roomId"
    }
}

nonisolated struct NewHandoff: Codable, Hashable, Sendable {
    var roomID: VideoRoom.ID
    var from: Teammate
    var to: Teammate
    var target: ContributionTarget

    enum CodingKeys: String, CodingKey {
        case from, to, target
        case roomID = "roomId"
    }
}

/// Fields for a new room. The server assigns the id and timestamps.
nonisolated struct NewVideoRoom: Codable, Hashable, Sendable {
    var title: String
    var stage: PipelineStatus = .idea
    var ideaID: Idea.ID?
    var scriptID: Script.ID?
    var contentItemID: ContentItem.ID?
    var brief = ""
    var researchNotes: [ResearchNote] = []

    enum CodingKeys: String, CodingKey {
        case title, stage, brief, researchNotes
        case ideaID = "ideaId"
        case scriptID = "scriptId"
        case contentItemID = "contentItemId"
    }
}

/// What a contribution is about. Encoded as one string: "brief",
/// "researchNotes", "titleOptions", "thumbnail", "shotList", "takes", or
/// "script.hook" (and so on per section).
///
/// "takes" is a Take Check summary: a report on one take, written by code
/// from the take's on-device transcript. It changes nothing when accepted.
nonisolated enum ContributionTarget: Hashable, Sendable, Codable {
    case brief
    case researchNotes
    case titleOptions
    case thumbnail
    case shotList
    case takes
    case script(ScriptSection)

    var rawValue: String {
        switch self {
        case .brief: "brief"
        case .researchNotes: "researchNotes"
        case .titleOptions: "titleOptions"
        case .thumbnail: "thumbnail"
        case .shotList: "shotList"
        case .takes: "takes"
        case .script(let section): "script.\(section.rawValue)"
        }
    }

    init?(rawValue: String) {
        switch rawValue {
        case "brief": self = .brief
        case "researchNotes": self = .researchNotes
        case "titleOptions": self = .titleOptions
        case "thumbnail": self = .thumbnail
        case "shotList": self = .shotList
        case "takes": self = .takes
        default:
            guard rawValue.hasPrefix("script."),
                  let section = ScriptSection(rawValue: String(rawValue.dropFirst("script.".count)))
            else { return nil }
            self = .script(section)
        }
    }

    var label: String {
        switch self {
        case .brief: "Brief"
        case .researchNotes: "Research notes"
        case .titleOptions: "Titles"
        case .thumbnail: "Thumbnail"
        case .shotList: "Shot list"
        case .takes: "Take check"
        case .script(let section): section.title
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let target = Self(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown target \(raw)")
        }
        self = target
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// Where a contribution stands. The creator is the director: nothing a
/// teammate proposes touches the creator's own text until it's accepted.
nonisolated enum ContributionStatus: String, Codable, CaseIterable, Sendable {
    case proposed, accepted, edited, dismissed
}

/// One teammate's proposal in a room, always labeled with what kind of
/// claim it is and how sure the team is.
///
/// Honesty is enforced here, not left to callers: without evidence, a Fact
/// becomes a Hypothesis and any confidence is capped at Exploratory. That
/// holds for every path in, including JSON from the server.
nonisolated struct Contribution: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let roomID: VideoRoom.ID
    let author: Teammate
    let kind: InsightKind
    let confidence: InsightConfidence
    /// What the claim rests on: real data points, memory entries, sources.
    let evidence: [String]
    /// The proposal itself. Updated when the creator edits it.
    var body: String
    let target: ContributionTarget
    var status: ContributionStatus
    let createdAt: Date

    init(
        id: String,
        roomID: VideoRoom.ID,
        author: Teammate,
        kind: InsightKind,
        confidence: InsightConfidence,
        evidence: [String],
        body: String,
        target: ContributionTarget,
        status: ContributionStatus = .proposed,
        createdAt: Date
    ) {
        let evidence = evidence
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let label = Self.honestLabel(kind: kind, confidence: confidence, evidence: evidence)
        self.id = id
        self.roomID = roomID
        self.author = author
        self.kind = label.kind
        self.confidence = label.confidence
        self.evidence = evidence
        self.body = body
        self.target = target
        self.status = status
        self.createdAt = createdAt
    }

    /// The label a claim is allowed to carry given its evidence.
    static func honestLabel(
        kind: InsightKind, confidence: InsightConfidence, evidence: [String]
    ) -> (kind: InsightKind, confidence: InsightConfidence) {
        let hasEvidence = evidence.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !hasEvidence else { return (kind, confidence) }
        return (kind == .fact ? .hypothesis : kind, .exploratory)
    }

    enum CodingKeys: String, CodingKey {
        case id, author, kind, confidence, evidence, body, target, status, createdAt
        case roomID = "roomId"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(String.self, forKey: .id),
            roomID: try c.decode(String.self, forKey: .roomID),
            author: try c.decode(Teammate.self, forKey: .author),
            kind: try c.decode(InsightKind.self, forKey: .kind),
            confidence: try c.decode(InsightConfidence.self, forKey: .confidence),
            evidence: try c.decodeIfPresent([String].self, forKey: .evidence) ?? [],
            body: try c.decode(String.self, forKey: .body),
            target: try c.decode(ContributionTarget.self, forKey: .target),
            status: try c.decode(ContributionStatus.self, forKey: .status),
            createdAt: try c.decode(Date.self, forKey: .createdAt)
        )
    }
}

/// Fields for a new contribution. Always starts as proposed.
nonisolated struct NewContribution: Codable, Hashable, Sendable {
    var roomID: VideoRoom.ID
    var author: Teammate
    var kind: InsightKind
    var confidence: InsightConfidence
    var evidence: [String]
    var body: String
    var target: ContributionTarget

    enum CodingKeys: String, CodingKey {
        case author, kind, confidence, evidence, body, target
        case roomID = "roomId"
    }
}

/// What Channel Memory holds: what the team should know about the channel.
nonisolated enum MemoryCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case voice, audience, format, lesson, avoid

    var id: Self { self }

    var label: String {
        switch self {
        case .voice: "Voice"
        case .audience: "Audience"
        case .format: "Format"
        case .lesson: "Lesson"
        case .avoid: "Avoid"
        }
    }
}

/// Who wrote a memory entry: the creator, or a teammate (which the creator
/// then kept). Encoded as "you" or the teammate's id ("analyst").
nonisolated enum MemorySource: Hashable, Sendable, Codable {
    case you
    case teammate(Teammate)

    var label: String {
        switch self {
        case .you: "You"
        case .teammate(let teammate): teammate.roleName
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "you" {
            self = .you
        } else if let teammate = Teammate(rawValue: raw) {
            self = .teammate(teammate)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown source \(raw)")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .you: try container.encode("you")
        case .teammate(let teammate): try container.encode(teammate.rawValue)
        }
    }
}

/// One thing the team remembers about the channel, readable by every
/// teammate and editable only by the creator.
nonisolated struct ChannelMemoryEntry: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var category: MemoryCategory
    var text: String
    let source: MemorySource
    let createdAt: Date
}

nonisolated struct NewMemoryEntry: Codable, Hashable, Sendable {
    var category: MemoryCategory
    var text: String
    var source: MemorySource = .you
}

// MARK: - Published videos

/// A published video and YouTube's own public counts for it, as the server
/// captured them over time. Nothing here is computed: every number is
/// YouTube's, with the date it was captured.
nonisolated struct PublishedVideo: Identifiable, Codable, Hashable, Sendable {
    /// YouTube's video id.
    let id: String
    var title: String
    let publishedAt: Date
    /// The Pipeline card for this video, when there is one.
    var contentItemID: ContentItem.ID?
    /// Captures, oldest first.
    var captures: [VideoCapture]

    enum CodingKeys: String, CodingKey {
        case id, title, publishedAt, captures
        case contentItemID = "contentItemId"
    }

    /// The newest capture: YouTube's counts "as of" its date.
    var latest: VideoCapture? { captures.max { $0.capturedAt < $1.capturedAt } }
}

/// YouTube's public counts at one moment. Likes and comments are nil when
/// the creator hides or disables them.
nonisolated struct VideoCapture: Codable, Hashable, Sendable {
    let capturedAt: Date
    let viewCount: Int
    var likeCount: Int?
    var commentCount: Int?
}

// MARK: - Dashboard

/// One capture of the channel's public stats. `ChannelSnapshot` in the schema.
nonisolated struct ChannelSnapshot: Codable, Hashable, Sendable {
    let capturedAt: Date
    let subscriberCount: Int
    let viewCount: Int
    let videoCount: Int
    var watchTimeMinutes: Int?
}

/// What the Home tab shows: the connected channel and its captured stats.
nonisolated struct DashboardSnapshot: Codable, Hashable, Sendable {
    /// nil when no YouTube channel is connected yet.
    var channelTitle: String?
    /// Real captures, oldest first. Sparklines plot only these; with fewer
    /// than two there is no trend to show.
    var history: [ChannelSnapshot]

    var latest: ChannelSnapshot? { history.last }
}

// MARK: - Sample data for previews

nonisolated enum SampleData {
    static let series: [Series] = [
        Series(id: "se1", title: "30-Day Challenges", description: "One habit, thirty days, filmed daily.", cadence: "Monthly"),
        Series(id: "se2", title: "Studio Builds", description: nil, cadence: nil),
    ]

    static let ideas: [Idea] = [
        Idea(id: "i1", title: "I tried posting every day for 30 days", notes: "Hook: show the day-30 analytics first", seriesId: "se1", episodeNumber: 1, createdAt: .now, updatedAt: .now),
        Idea(id: "i2", title: "Studio tour on a $0 budget", notes: nil, createdAt: .now, updatedAt: .now),
    ]

    /// Preview fixture: twelve published videos, newest first. Captures are
    /// daily for the first nine days, then one recent capture. The newest is
    /// only 3 days old, so its 7-day numbers don't exist yet.
    static let publishedVideos: [PublishedVideo] = {
        // (id, title, days since publish, views by day 7, likes by day 7, comments by day 7, views now)
        let rows: [(String, String, Int, Int, Int, Int, Int)] = [
            ("v12", "Lighting a room with one lamp", 3, 0, 0, 0, 620),
            ("v11", "The $0 thumbnail workflow", 12, 1_240, 96, 31, 1_610),
            ("v10", "My whole edit, start to finish, on a phone", 25, 880, 61, 12, 1_330),
            ("v9", "Why I stopped uploading every week", 40, 1_020, 88, 44, 1_900),
            ("v8", "Five B-roll shots for any video", 52, 760, 40, 9, 1_150),
            ("v7", "Scripting in 20 minutes", 66, 940, 70, 18, 1_480),
            ("v6", "What 1,000 subscribers taught me", 80, 1_310, 120, 57, 2_640),
            ("v5", "Cheap mic, good sound", 94, 690, 38, 11, 1_200),
            ("v4", "Desk setup for small rooms", 108, 820, 52, 14, 1_560),
            ("v3", "How I plan a month of videos", 122, 1_100, 77, 25, 2_010),
            ("v2", "Editing faster with markers", 136, 640, 30, 7, 1_050),
            ("v1", "My first video, re-watched", 150, 450, 22, 19, 900),
        ]
        let calendar = Calendar.current
        return rows.map { id, title, age, views7, likes7, comments7, viewsNow in
            let published = calendar.date(byAdding: .day, value: -age, to: .now) ?? .now
            func at(_ day: Int) -> Date { calendar.date(byAdding: .day, value: day, to: published) ?? published }
            var captures: [VideoCapture] = []
            if age < 7 {
                // Too new for a day-7 capture: daily so far.
                for day in 1...age {
                    let share = Double(day) / Double(age)
                    captures.append(VideoCapture(
                        capturedAt: at(day),
                        viewCount: Int(Double(viewsNow) * share),
                        likeCount: Int(Double(viewsNow) * share * 0.07),
                        commentCount: Int(Double(viewsNow) * share * 0.02)
                    ))
                }
            } else {
                for day in 1...min(9, age) {
                    // Most views arrive early; day 7 lands exactly on the row's numbers.
                    let share = (1 - pow(0.62, Double(day))) / (1 - pow(0.62, 7))
                    captures.append(VideoCapture(
                        capturedAt: at(day),
                        viewCount: Int((Double(views7) * share).rounded()),
                        likeCount: Int((Double(likes7) * share).rounded()),
                        commentCount: Int((Double(comments7) * share).rounded())
                    ))
                }
                if age > 9 {
                    captures.append(VideoCapture(
                        capturedAt: calendar.date(byAdding: .hour, value: -2, to: .now) ?? .now,
                        viewCount: viewsNow,
                        likeCount: Int(Double(likes7) * Double(viewsNow) / Double(views7)),
                        commentCount: comments7 + 3
                    ))
                }
            }
            return PublishedVideo(
                id: id, title: title, publishedAt: published,
                contentItemID: ["v11": "c6", "v10": "c5", "v9": "c4"][id], captures: captures
            )
        }
    }()

    /// Shaped like the server's rule-based Growth Coach, with its stable
    /// ids (src/lib/growth-coach/coach.ts), so previews map next steps the
    /// way the live app does. Index 1 carries a real-looking daily series.
    static let insights: [CoachInsight] = [
        CoachInsight(
            id: "fact-overview", type: .fact, confidence: .high,
            message: "Your channel currently has 1,251 subscribers and 41 published videos."
        ),
        CoachInsight(
            id: "pattern-trend-up", type: .pattern, confidence: .high,
            message: "Views in the last week are trending up compared to a month ago (roughly 18% higher).",
            evidence: "Based on comparing average daily views across the two periods.",
            trendData: [120, 180, 150, 210, 260, 240, 300]
        ),
        CoachInsight(
            id: "recommendation-momentum", type: .recommendation, confidence: .medium,
            message: "Whatever you changed recently seems to be working. Consider keeping a similar upload style or topic for your next couple of videos to see if the trend holds."
        ),
        CoachInsight(
            id: "recommendation-consistency", type: .recommendation, confidence: .medium,
            message: "Focusing on consistent upload frequency over the next few weeks is usually the highest-leverage thing to try first."
        ),
    ]

    static let pipeline: [ContentItem] = [
        ContentItem(
            id: "c1", title: "30 days of daily uploads", status: .filming,
            dueDate: Calendar.current.date(byAdding: .day, value: 2, to: .now),
            ideaId: "i1", scriptId: "s1"
        ),
        ContentItem(id: "c2", title: "Studio tour", status: .idea),
        ContentItem(
            id: "c3", title: "Thumbnail teardown", status: .editing,
            dueDate: Calendar.current.date(byAdding: .day, value: 5, to: .now),
            scriptId: "s2"
        ),
        // Already out: what the Researcher's listPastTitles sees.
        ContentItem(
            id: "c4", title: "Why I stopped uploading every week", status: .published,
            dueDate: Calendar.current.date(byAdding: .day, value: -40, to: .now)
        ),
        ContentItem(
            id: "c5", title: "My whole edit, start to finish, on a phone", status: .published,
            dueDate: Calendar.current.date(byAdding: .day, value: -25, to: .now)
        ),
        ContentItem(
            id: "c6", title: "The $0 thumbnail workflow", status: .published,
            dueDate: Calendar.current.date(byAdding: .day, value: -12, to: .now)
        ),
    ]

    static let scripts: [Script] = [
        Script(
            id: "s1",
            title: "I tried posting every day for 30 days",
            hook: "Day 30. This is the graph that made me stop.",
            intro: "A month ago I promised a video every single day. Here's what actually happened.",
            body: "Week one felt easy. Week two the ideas ran dry, so I started filming whatever was in front of me.",
            outro: "Would I do it again? Only with a backlog of scripts. Tell me what you'd try next.",
            hookComplete: true,
            introComplete: true,
            bodyComplete: false,
            outroComplete: false,
            ideaId: "i1",
            updatedAt: .now
        ),
        Script(
            id: "s2",
            title: "Thumbnail teardown",
            hook: "",
            intro: "",
            body: "",
            outro: "",
            hookComplete: false,
            introComplete: false,
            bodyComplete: false,
            outroComplete: false,
            ideaId: nil,
            updatedAt: .now
        ),
    ]

    static let healthScore = HealthScore(
        score: 72,
        label: .good,
        summary: "Steady uploads and growing views. Consistency is the biggest lever left.",
        type: .pattern,
        confidence: .medium
    )

    /// What the server answers with no YouTube channel connected.
    static let insufficientHealthScore = HealthScore(
        score: 0,
        label: .insufficientData,
        summary: "Connect YouTube and give it a couple of weeks of uploads to get a score.",
        type: .fact,
        confidence: .exploratory
    )

    /// Preview fixture: seven daily captures, ending today.
    static let dashboard = DashboardSnapshot(
        channelTitle: "Sample Channel",
        history: [
            (1_180, 41_200, 38), (1_192, 42_050, 38), (1_201, 42_900, 39), (1_215, 44_100, 39),
            (1_230, 45_350, 40), (1_236, 46_000, 40), (1_251, 47_420, 41),
        ]
        .enumerated()
        .map { offset, stats in
            ChannelSnapshot(
                capturedAt: Calendar.current.date(byAdding: .day, value: offset - 6, to: .now) ?? .now,
                subscriberCount: stats.0,
                viewCount: stats.1,
                videoCount: stats.2
            )
        }
    )

    // MARK: The team

    private static func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
    }

    static let rooms: [VideoRoom] = [
        VideoRoom(
            id: "r1",
            title: "I tried posting every day for 30 days",
            stage: .filming,
            ideaID: "i1",
            scriptID: "s1",
            contentItemID: "c1",
            brief: "An honest diary of 30 daily uploads: what broke, what grew, and whether it was worth it. For small creators tempted by \"just post more\" advice. Angle: the numbers, shown first, then the cost.",
            titleOptions: [
                "I posted every day for 30 days. Here's the graph.",
                "30 days of daily uploads (honest results)",
                "What posting daily actually did to my channel",
            ],
            shotList: [
                "Cold open: day-30 analytics on screen, no talking",
                "Desk wide: \"A month ago I made a promise\"",
                "B-roll: calendar with 30 crossed-off days",
                "Screen recording: week-by-week views",
                "Walk-and-talk outro",
            ],
            createdAt: daysAgo(12),
            updatedAt: daysAgo(1)
        ),
        VideoRoom(
            id: "r2",
            title: "Thumbnail teardown",
            stage: .editing,
            scriptID: "s2",
            contentItemID: "c3",
            brief: "Redesign five of my own old thumbnails live, explaining each change. For creators who make their own thumbnails.",
            titleOptions: ["I redesigned my worst thumbnails"],
            shotList: ["Screen recording: before and after, side by side"],
            createdAt: daysAgo(20),
            updatedAt: daysAgo(3)
        ),
        VideoRoom(
            id: "r3",
            title: "Studio tour on a $0 budget",
            stage: .idea,
            ideaID: "i2",
            contentItemID: "c2",
            brief: "",
            titleOptions: [],
            shotList: [],
            // Untouched for over a week, so the Producer's standup lists it
            // as stuck.
            createdAt: daysAgo(9),
            updatedAt: daysAgo(9),
            researchNotes: [
                ResearchNote(
                    id: "n1",
                    text: "Pegboard wall from scrap plywood, lights clamped to a bookshelf. Most of the gear was already in the house.",
                    link: URL(string: "https://www.youtube.com/watch?v=example"),
                    addedAt: daysAgo(9)
                ),
            ]
        ),
    ]

    static let handoffs: [Handoff] = [
        Handoff(id: "h1", roomID: "r1", from: .researcher, to: .writer, target: .brief, createdAt: daysAgo(10)),
    ]

    static let contributions: [Contribution] = [
        Contribution(
            id: "k1", roomID: "r1", author: .researcher,
            kind: .fact, confidence: .high,
            evidence: ["Channel snapshot: 41 public videos", "4 uploads in the last 30 days"],
            body: "Before this challenge you uploaded 4 videos in the last 30 days. Daily posting means 30 in the same stretch.",
            target: .brief, status: .accepted, createdAt: daysAgo(10)
        ),
        Contribution(
            id: "k2", roomID: "r1", author: .writer,
            kind: .recommendation, confidence: .medium,
            evidence: [
                "Channel Memory (Format): cold open on the result",
                "Hook (10 words): Day 30. This is the graph that made me stop.",
            ],
            body: "Day 30. One graph. And the night I almost quit.",
            target: .script(.hook), status: .proposed, createdAt: daysAgo(1)
        ),
        Contribution(
            id: "k3", roomID: "r1", author: .packager,
            kind: .hypothesis, confidence: .exploratory,
            evidence: [],
            body: "I posted every day for 30 days. Here's the graph.\nWhy: it names the payoff instead of describing it.",
            target: .titleOptions, status: .proposed, createdAt: daysAgo(1)
        ),
        Contribution(
            id: "k4", roomID: "r1", author: .director,
            kind: .recommendation, confidence: .medium,
            evidence: [
                "Shot list has no shot showing the daily routine",
                "Title: I tried posting every day for 30 days",
            ],
            body: "Add a fast montage of 30 desk setups, one second each, to show the grind without telling it.",
            target: .shotList, status: .dismissed, createdAt: daysAgo(4)
        ),
        Contribution(
            id: "k5", roomID: "r2", author: .analyst,
            kind: .pattern, confidence: .medium,
            evidence: ["Your last 8 uploads: the 3 with a face on the thumbnail got the most views"],
            body: "Thumbnails with your face have done best on recent uploads. Worth showing that in the teardown.",
            target: .brief, status: .edited, createdAt: daysAgo(6)
        ),
        Contribution(
            id: "k6", roomID: "r2", author: .producer,
            kind: .recommendation, confidence: .high,
            evidence: ["Pipeline: due in 5 days, stage Editing", "Script has no hook or intro yet"],
            body: "The script is still empty and this is due in 5 days. Draft the hook today so editing isn't blocked.",
            target: .script(.hook), status: .proposed, createdAt: daysAgo(0)
        ),
    ]

    static let channelMemory: [ChannelMemoryEntry] = [
        ChannelMemoryEntry(
            id: "m1", category: .voice,
            text: "Dry, self-aware humor. Never hype words like \"insane\" or \"crazy\".",
            source: .you, createdAt: daysAgo(30)
        ),
        ChannelMemoryEntry(
            id: "m2", category: .audience,
            text: "Small creators (under 5k subscribers) who film on a phone and edit at night.",
            source: .you, createdAt: daysAgo(30)
        ),
        ChannelMemoryEntry(
            id: "m3", category: .format,
            text: "8 to 12 minutes. Cold open on the result, then rewind.",
            source: .you, createdAt: daysAgo(28)
        ),
        ChannelMemoryEntry(
            id: "m4", category: .lesson,
            text: "Videos that show real numbers on screen get more comments than ones that only talk about them.",
            source: .teammate(.analyst), createdAt: daysAgo(9)
        ),
        ChannelMemoryEntry(
            id: "m5", category: .avoid,
            text: "No sponsor reads in the first two minutes.",
            source: .you, createdAt: daysAgo(15)
        ),
    ]
}
