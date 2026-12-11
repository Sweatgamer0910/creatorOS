//
//  NextUpCard.swift
//  CreatorOS
//
//  The pipeline item due soonest, so the next video is always obvious.
//

import SwiftUI

struct NextUpCard: View {
    /// nil when nothing in the pipeline has a due date.
    let item: ContentItem?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Eyebrow(text: "Next up")

            if let item, let due = item.dueDate {
                Text(item.title)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                // One line when it fits; stacked at large text sizes so the
                // chip and dates never wrap mid-word.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Theme.Space.sm) { dueDetails(item: item, due: due) }
                    VStack(alignment: .leading, spacing: Theme.Space.xs) { dueDetails(item: item, due: due) }
                }
            } else {
                Text("Nothing scheduled")
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Give a video in your Pipeline a filming or publish date and the next one due shows up here.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func dueDetails(item: ContentItem, due: Date) -> some View {
        StageChip(status: item.status)
            .fixedSize()
        Text(DueDate.relative(due))
            .font(Theme.Font.body)
            .foregroundStyle(DueDate.isOverdue(due) ? Theme.Palette.danger : Theme.Palette.text)
        Text(due.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.textMuted)
    }
}

/// The pipeline stage as a small capsule.
struct StageChip: View {
    let status: PipelineStatus

    var body: some View {
        Text(status.label.uppercased())
            .font(Theme.Font.eyebrow)
            .tracking(1)
            .foregroundStyle(Theme.Palette.text)
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, Theme.Space.xs)
            .background(Capsule().fill(Theme.Palette.surfaceRaised))
            .overlay(Capsule().strokeBorder(Theme.Palette.border))
            .accessibilityLabel("Stage: \(status.label)")
    }
}

/// "Due tomorrow", "Overdue by 2 days", counted in calendar days.
enum DueDate {
    static func days(until date: Date, from now: Date = .now) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
    }

    static func isOverdue(_ date: Date, now: Date = .now) -> Bool {
        days(until: date, from: now) < 0
    }

    static func relative(_ date: Date, now: Date = .now) -> String {
        switch days(until: date, from: now) {
        case 0: "Due today"
        case 1: "Due tomorrow"
        case -1: "Overdue by 1 day"
        case let days where days < 0: "Overdue by \(-days) days"
        case let days: "Due in \(days) days"
        }
    }
}

#Preview("Next up") {
    ScrollView {
        VStack(spacing: Theme.Space.base) {
            NextUpCard(item: SampleData.pipeline[0])
            NextUpCard(item: nil)
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
