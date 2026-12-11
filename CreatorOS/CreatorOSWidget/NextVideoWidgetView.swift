//
//  NextVideoWidgetView.swift
//  CreatorOSWidget
//
//  The small and medium layouts, styled with Theme.
//

import SwiftUI
import WidgetKit

struct NextVideoWidgetView: View {
    let entry: NextVideoEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch entry.state {
        case .unavailable:
            MessageView(text: "Widgets arrive on this iPhone in a later CreatorOS update.")
        case .waitingForApp:
            MessageView(text: "Open CreatorOS once to load your next video.")
        case .ready(let snapshot):
            if family == .systemMedium {
                HStack(alignment: .top, spacing: Theme.Space.base) {
                    NextVideoSection(next: snapshot.nextVideo, now: entry.date, isSampleData: snapshot.isSampleData)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Rectangle()
                        .fill(Theme.Palette.border)
                        .frame(width: 1)
                        .accessibilityHidden(true)
                    HealthSection(health: snapshot.health)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                NextVideoSection(next: snapshot.nextVideo, now: entry.date, isSampleData: snapshot.isSampleData)
            }
        }
    }
}

/// Title, days left and stage of the next video due.
private struct NextVideoSection: View {
    let next: WidgetSnapshot.NextVideo?
    let now: Date
    let isSampleData: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility text sizes a widget can't fit everything, so
        // keep what matters most: the title and how long is left.
        let isCompact = dynamicTypeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if !isCompact {
                Eyebrow(text: "Next video due")
            }
            if let next {
                Text(next.title)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .lineLimit(isCompact ? 3 : 2)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                DaysLeft(dueDate: next.dueDate, now: now)
                HStack(spacing: Theme.Space.xs) {
                    if !isCompact {
                        StageChip(status: next.stage)
                    }
                    if isSampleData { SampleTag() }
                }
            } else {
                Text("Nothing scheduled")
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                Text("Add a due date to a video in Pipeline.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                Spacer(minLength: 0)
                if isSampleData { SampleTag() }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .combine)
    }
}

/// "2 days left", "Today", "3 days overdue", counted in calendar days.
private struct DaysLeft: View {
    let dueDate: Date
    let now: Date

    var body: some View {
        let days = DueDate.days(until: dueDate, from: now)
        let (amount, suffix): (String, String) = switch days {
        case 0: ("Today", "")
        case 1: ("1 day", "left")
        case let days where days < 0: ("\(-days) \(days == -1 ? "day" : "days")", "overdue")
        default: ("\(days) days", "left")
        }
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
            Text(amount)
                .font(Theme.Font.metricSmall)
                .foregroundStyle(days < 0 ? Theme.Palette.danger : Theme.Palette.text)
            if !suffix.isEmpty {
                Text(suffix)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// The health score ring, its label and the honesty badge.
private struct HealthSection: View {
    let health: HealthScore?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Eyebrow(text: dynamicTypeSize.isAccessibilitySize ? "Health" : "Channel health")
            if let health {
                let hasScore = health.label != .insufficientData
                HStack(spacing: Theme.Space.sm) {
                    ScoreRing(
                        score: hasScore ? health.score : nil,
                        tint: health.label.tint,
                        diameter: Theme.Size.scoreRingCompact,
                        lineWidth: Theme.Size.scoreRingCompactStroke
                    )
                    // "Insufficient Data" won't fit beside the ring.
                    Text(hasScore ? health.label.rawValue : "No score yet")
                        .font(Theme.Font.h3)
                        .foregroundStyle(health.label.tint)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                // Every score carries its kind and confidence.
                InsightBadge(kind: health.type, confidence: health.confidence)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Text("Your score appears once your channel is connected.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                Spacer(minLength: 0)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        guard let health else { return "Channel health: no score yet." }
        let score = health.label == .insufficientData ? "no score yet" : "\(health.score) out of 100"
        return "Channel health: \(score), \(health.label.rawValue). \(health.type.label), \(health.confidence.label) confidence."
    }
}

/// Marks content that comes from sample data, not the user's channel.
private struct SampleTag: View {
    var body: some View {
        Text("Sample")
            .font(Theme.Font.eyebrow)
            .foregroundStyle(Theme.Palette.textMuted)
            .accessibilityLabel("Sample data")
    }
}

private struct MessageView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Eyebrow(text: "CreatorOS")
            Text(text)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private extension NextVideoEntry {
    static let sample = NextVideoEntry(date: .now, state: .ready(.sample))
    static let nothingScheduled = NextVideoEntry(date: .now, state: .ready(WidgetSnapshot(
        nextVideo: nil,
        health: HealthScore(
            score: 0,
            label: .insufficientData,
            summary: "",
            type: .fact,
            confidence: .exploratory
        ),
        isSampleData: true,
        updatedAt: .now
    )))
    static let overdue = NextVideoEntry(
        date: Calendar.current.date(byAdding: .day, value: 4, to: .now) ?? .now,
        state: .ready(.sample)
    )
}

#Preview("Small", as: .systemSmall) {
    CreatorOSWidget()
} timeline: {
    NextVideoEntry.sample
    NextVideoEntry.overdue
    NextVideoEntry.nothingScheduled
    NextVideoEntry(date: .now, state: .waitingForApp)
    NextVideoEntry(date: .now, state: .unavailable)
}

#Preview("Medium", as: .systemMedium) {
    CreatorOSWidget()
} timeline: {
    NextVideoEntry.sample
    NextVideoEntry.overdue
    NextVideoEntry.nothingScheduled
}
