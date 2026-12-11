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

enum InsightKind: String, Codable, CaseIterable, Sendable {
    case fact, pattern, recommendation, hypothesis

    var label: String {
        switch self {
        case .fact: "Fact"
        case .pattern: "Pattern"
        case .recommendation: "Recommendation"
        case .hypothesis: "Hypothesis"
        }
    }

    var tint: Color {
        switch self {
        case .fact: Theme.Palette.text
        case .pattern: Theme.Palette.teal
        case .recommendation: Theme.Palette.accent
        case .hypothesis: Theme.Palette.textMuted
        }
    }
}

enum InsightConfidence: String, Codable, CaseIterable, Sendable {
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
struct CoachInsight: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let type: InsightKind
    let confidence: InsightConfidence
    let message: String
    var evidence: String?
    /// Real daily series behind a trend claim. Never synthetic.
    var trendData: [Double]?
}

/// HealthScore in src/lib/health-score/types.ts.
struct HealthScore: Codable, Hashable, Sendable {
    enum Label: String, Codable, Sendable {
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

struct Idea: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var notes: String?
    var seriesId: String?
    var episodeNumber: Int?
    let createdAt: Date
    var updatedAt: Date
}

struct Series: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var description: String?
    var cadence: String?
}

/// Script Studio's four-section script.
struct Script: Identifiable, Codable, Hashable, Sendable {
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
enum PipelineStatus: String, Codable, CaseIterable, Identifiable, Sendable {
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
struct ContentItem: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var title: String
    var status: PipelineStatus
    var dueDate: Date?
    var ideaId: String?
    var scriptId: String?
}

// MARK: - Sample data for previews

enum SampleData {
    static let ideas: [Idea] = [
        Idea(id: "i1", title: "I tried posting every day for 30 days", notes: "Hook: show the day-30 analytics first", createdAt: .now, updatedAt: .now),
        Idea(id: "i2", title: "Studio tour on a $0 budget", notes: nil, createdAt: .now, updatedAt: .now),
    ]

    static let insights: [CoachInsight] = [
        CoachInsight(id: "fact-uploads", type: .fact, confidence: .high, message: "You uploaded 4 videos in the last 30 days."),
        CoachInsight(id: "pattern-cadence", type: .pattern, confidence: .medium, message: "Uploads roughly every 6 days.", trendData: [120, 180, 150, 210, 260, 240, 300]),
        CoachInsight(id: "rec-schedule", type: .recommendation, confidence: .medium, message: "Tighten the schedule to build a viewing habit."),
    ]

    static let pipeline: [ContentItem] = [
        ContentItem(id: "c1", title: "30 days of daily uploads", status: .filming),
        ContentItem(id: "c2", title: "Studio tour", status: .idea),
        ContentItem(id: "c3", title: "Thumbnail teardown", status: .editing),
    ]
}
