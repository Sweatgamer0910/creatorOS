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
