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

    /// ~150 words per minute, always presented as an estimate.
    var estimatedReadMinutes: Double {
        let words = [hook, intro, body, outro]
            .joined(separator: " ")
            .split(whereSeparator: \.isWhitespace)
        return Double(words.count) / 150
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
}

/// Fields for a new idea. The server assigns the id and timestamps.
nonisolated struct NewIdea: Codable, Hashable, Sendable {
    var title: String
    var notes: String?
    var seriesId: String?
    var episodeNumber: Int?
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

    static let insights: [CoachInsight] = [
        CoachInsight(id: "fact-uploads", type: .fact, confidence: .high, message: "You uploaded 4 videos in the last 30 days.", evidence: "Counted from your channel's public upload list."),
        CoachInsight(id: "pattern-cadence", type: .pattern, confidence: .medium, message: "Uploads roughly every 6 days.", evidence: "Average gap between your last 8 uploads. Daily views over the past week below.", trendData: [120, 180, 150, 210, 260, 240, 300]),
        CoachInsight(id: "rec-schedule", type: .recommendation, confidence: .medium, message: "Tighten the schedule to build a viewing habit."),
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
}
