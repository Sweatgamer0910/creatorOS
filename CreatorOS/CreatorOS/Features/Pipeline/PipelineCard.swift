//
//  PipelineCard.swift
//  CreatorOS
//
//  One video on the Pipeline board: its title, due date (danger when
//  overdue) and what it's missing ("Needs an intro"). Tapping it opens its
//  room. Drag it to another stage; everything else is in the context menu
//  (Open Room, Open Script, Edit Idea, Move to the next stage, Move
//  Elsewhere…, Set Due Date, Remove from Pipeline), which VoiceOver gets as
//  actions too.
//

import SwiftUI

struct PipelineCard: View {
    let item: ContentItem
    let model: PipelineModel
    let missing: String?
    let onEditIdea: (Idea) -> Void
    let onEditDate: (ContentItem) -> Void

    var body: some View {
        opener
            .contentShape(.dragPreview, RoundedRectangle(cornerRadius: Theme.Radius.lg))
            .onDrag {
                // Pick-up: a light tap, then the card's id travels as text.
                Haptics.impact(.light)
                return NSItemProvider(object: item.id as NSString)
            }
            .pipelineActions(item: item, model: model, onEditIdea: onEditIdea, onEditDate: onEditDate)
    }

    /// The card opens its room (or, without one, its script).
    @ViewBuilder
    private var opener: some View {
        if let route = model.route(for: item) {
            NavigationLink(value: route) { face }
                .buttonStyle(.plain)
                .zoomSource(id: route)
                .accessibilityHint(route.hint)
        } else {
            face
        }
    }

    private var face: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(item.title)
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if let due = item.dueDate {
                DueLine(due: due, isPublished: item.status == .published)
            }
            if let missing {
                Text(missing)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            PendingSyncBadge(kind: .contentItem, id: item.id)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: Theme.Space.md)
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.lg))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Actions

extension View {
    /// The Pipeline's actions on one video, shared by the Board's cards
    /// and the Schedule's rows: the context menu, the same actions for
    /// VoiceOver, and Remove's confirmation, attached here.
    func pipelineActions(
        item: ContentItem, model: PipelineModel,
        onEditIdea: @escaping (Idea) -> Void,
        onEditDate: @escaping (ContentItem) -> Void
    ) -> some View {
        modifier(PipelineActions(item: item, model: model, onEditIdea: onEditIdea, onEditDate: onEditDate))
    }
}

private struct PipelineActions: ViewModifier {
    let item: ContentItem
    let model: PipelineModel
    let onEditIdea: (Idea) -> Void
    let onEditDate: (ContentItem) -> Void

    @State private var confirmingRemove = false

    private var dateTitle: String { item.dueDate == nil ? "Set Due Date" : "Change Due Date" }

    private var otherStages: [PipelineStatus] {
        PipelineStatus.allCases.filter { $0 != item.status }
    }

    func body(content: Content) -> some View {
        content
            .contextMenu { menu }
            .accessibilityActions {
                ForEach(otherStages) { status in
                    Button("Move to \(status.label)") { move(to: status) }
                }
                Button(dateTitle) { onEditDate(item) }
                if let idea = model.idea(for: item) {
                    Button("Edit Idea") { onEditIdea(idea) }
                }
                Button("Remove from Pipeline") { confirmingRemove = true }
            }
            .confirmationDialog(
                "Remove “\(item.title)” from the Pipeline?",
                isPresented: $confirmingRemove,
                titleVisibility: .visible
            ) {
                Button("Remove from Pipeline", role: .destructive) {
                    Task { await model.remove(item.id) }
                }
            } message: {
                Text("Its idea, script and room stay.")
            }
    }

    @ViewBuilder
    private var menu: some View {
        if let room = model.roomDestination(for: item) {
            NavigationLink(value: PipelineRoute.room(room)) {
                Label("Open Room", systemImage: "door.left.hand.open")
            }
        }
        if let script = model.script(for: item) {
            NavigationLink(value: PipelineRoute.script(script.id)) {
                Label("Open Script", systemImage: "doc.text")
            }
        }
        if let idea = model.idea(for: item) {
            Button("Edit Idea", systemImage: "lightbulb") { onEditIdea(idea) }
        }
        // The usual move, one tap away; every other stage in the submenu.
        let next = PipelineSchedule.neighbour(of: item.status, by: 1)
        if let next {
            Button("Move to \(next.label)", systemImage: "arrow.right") { move(to: next) }
        }
        Menu(next == nil ? "Move to…" : "Move Elsewhere…", systemImage: "arrow.left.arrow.right") {
            ForEach(otherStages.filter { $0 != next }) { status in
                Button(status.label) { move(to: status) }
            }
        }
        Button(dateTitle, systemImage: "calendar") { onEditDate(item) }
        Divider()
        Button("Remove from Pipeline", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
            confirmingRemove = true
        }
    }

    private func move(to status: PipelineStatus) {
        Task { await model.move(item.id, to: status) }
    }
}

// MARK: - Due line

/// "Due in 3 days · Thu, Dec 14"; overdue in danger, as everywhere.
struct DueLine: View {
    let due: Date
    let isPublished: Bool

    private var isOverdue: Bool { !isPublished && DueDate.isOverdue(due) }

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: isOverdue ? "exclamationmark.circle" : "calendar")
                .accessibilityHidden(true)
            Text(isPublished
                 ? due.formatted(.dateTime.month(.abbreviated).day())
                 : "\(DueDate.relative(due)) · \(due.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))")
        }
        .font(Theme.Font.caption)
        .foregroundStyle(isOverdue ? Theme.Palette.danger : Theme.Palette.textMuted)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Cards") {
    let model = PipelineModel(api: MockCreatorAPI(latency: .zero))
    VStack(spacing: Theme.Space.md) {
        ForEach(SampleData.pipeline.prefix(3)) { item in
            PipelineCard(
                item: item, model: model,
                missing: item.status == .idea ? "Needs a script" : nil,
                onEditIdea: { _ in }, onEditDate: { _ in }
            )
        }
    }
    .padding(Theme.Space.base)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
