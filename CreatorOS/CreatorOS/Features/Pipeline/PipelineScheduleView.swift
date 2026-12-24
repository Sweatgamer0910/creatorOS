//
//  PipelineScheduleView.swift
//  CreatorOS
//
//  The Pipeline by date: every video still to come, soonest first, grouped
//  Overdue, This Week, Next Week and Later, then No Date. Each row shows
//  its due date, what it's missing and its Stage Track, opens its room on
//  tap, and has the same context menu as a Board card.
//

import SwiftUI

struct PipelineScheduleView: View {
    let model: PipelineModel
    let takeCount: (VideoRoom.ID) -> Int
    let onEditIdea: (Idea) -> Void
    let onEditDate: (ContentItem) -> Void

    var body: some View {
        let sections = model.schedule()
        List {
            if sections.isEmpty {
                EmptyStateView(
                    systemImage: "calendar",
                    title: "Nothing still to come",
                    message: "Every video here is published. They stay on the Board; new ones show up here by date."
                )
                .listRowBackground(Color.clear)
            }
            ForEach(sections) { section in
                Section {
                    ForEach(section.items) { item in
                        row(for: item)
                    }
                } header: {
                    Text(section.group.title)
                        .accessibilityAddTraits(.isHeader)
                } footer: {
                    if section.group == .noDate {
                        Text("Long-press a video and choose Set Due Date to place it in its week.")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .syncRefreshable { await model.load() }
    }

    @ViewBuilder
    private func row(for item: ContentItem) -> some View {
        let missing = model.missing(for: item, takeCount: takeCount)
        Group {
            if let route = model.route(for: item) {
                NavigationLink(value: route) {
                    ScheduleRow(item: item, missing: missing)
                }
                .zoomSource(id: route)
                .accessibilityHint(route.hint)
            } else {
                ScheduleRow(item: item, missing: missing)
            }
        }
        .pipelineActions(item: item, model: model, onEditIdea: onEditIdea, onEditDate: onEditDate)
    }
}

/// One video by date: the title, when it's due, what it's missing and
/// where it is.
private struct ScheduleRow: View {
    let item: ContentItem
    let missing: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(item.title)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .multilineTextAlignment(.leading)
            if let due = item.dueDate {
                DueLine(due: due, isPublished: false)
            }
            if let missing {
                Text(missing)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            StageTrack(stage: item.status, size: .compact)
                .padding(.top, Theme.Space.xs)
            PendingSyncBadge(kind: .contentItem, id: item.id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .combine)
        .accessibilityValue("Stage: \(item.status.label)")
    }
}

#Preview("Schedule") {
    @Previewable @State var model = PipelineModel(api: MockCreatorAPI(latency: .zero))
    NavigationStack {
        PipelineScheduleView(model: model, takeCount: { _ in 0 }, onEditIdea: { _ in }, onEditDate: { _ in })
            .background(Theme.Palette.background)
            .navigationTitle("Pipeline")
    }
    .task { await model.load() }
    .preferredColorScheme(.dark)
}
