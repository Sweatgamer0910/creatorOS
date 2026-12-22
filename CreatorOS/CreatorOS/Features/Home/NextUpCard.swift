//
//  NextUpCard.swift
//  CreatorOS
//
//  The pipeline item due soonest, so the next video is always obvious.
//  Tap its date to change it. With nothing scheduled, it offers a date for
//  the video changed most recently.
//

import SwiftUI

struct NextUpCard: View {
    /// nil when nothing in the pipeline has a due date.
    let item: ContentItem?
    /// An unpublished video without a date, offered when nothing is due.
    var undated: ContentItem?
    var onEditDate: (ContentItem) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Eyebrow(text: "Next up")

            if let item, let due = item.dueDate {
                Text(item.title)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    onEditDate(item)
                } label: {
                    // One line when it fits; stacked at large text sizes so
                    // the chip and dates never wrap mid-word.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Theme.Space.sm) { dueDetails(item: item, due: due) }
                        VStack(alignment: .leading, spacing: Theme.Space.xs) { dueDetails(item: item, due: due) }
                    }
                    .frame(minHeight: Theme.Size.minTapTarget, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Changes the due date")
            } else {
                Text("Nothing scheduled")
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let undated {
                    Text("Give \u{201C}\(undated.title)\u{201D} a date and it shows here, with a reminder on the day if you want one.")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        onEditDate(undated)
                    } label: {
                        Label("Set Due Date", systemImage: "calendar.badge.plus")
                    }
                    .buttonStyle(.creatorSecondary)
                } else {
                    Text("Save an idea in Idea Lab, give its video a date, and the next one due shows up here.")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .contain)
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
            NextUpCard(item: nil, undated: SampleData.pipeline[1])
            NextUpCard(item: nil)
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
