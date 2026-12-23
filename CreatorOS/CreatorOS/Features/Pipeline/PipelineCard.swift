//
//  PipelineCard.swift
//  CreatorOS
//
//  One video on the Pipeline board: its title, due date (danger when
//  overdue; tap it to change it), and links to its room, idea and script.
//  Drag it to another stage, or use "Move to…" (also offered to VoiceOver
//  as actions). "Set Due Date" is in the context menu too.
//

import SwiftUI

struct PipelineCard: View {
    let item: ContentItem
    let model: PipelineModel
    let onEditIdea: (Idea) -> Void
    let onEditDate: (ContentItem) -> Void

    private var dateActionTitle: String { item.dueDate == nil ? "Set Due Date" : "Change Due Date" }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(item.title)
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            if let due = item.dueDate {
                Button {
                    onEditDate(item)
                } label: {
                    DueLine(due: due, isPublished: item.status == .published)
                        .frame(minHeight: Theme.Size.minTapTarget, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Changes the due date")
            }
            PendingSyncBadge(kind: .contentItem, id: item.id)
            links
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: Theme.Space.md)
        // The card is what the room or script zooms out of.
        .modifier(CardZoomSources(routes: zoomRoutes))
        .contentShape(.dragPreview, RoundedRectangle(cornerRadius: Theme.Radius.lg))
        .onDrag {
            // Pick-up: a light tap, then the card's id travels as text.
            Haptics.impact(.light)
            return NSItemProvider(object: item.id as NSString)
        }
        .contextMenu { moveMenu }
        .accessibilityElement(children: .contain)
        .accessibilityActions {
            Button(dateActionTitle) { onEditDate(item) }
            ForEach(otherStages) { status in
                Button("Move to \(status.label)") { move(to: status) }
            }
        }
    }

    // MARK: Links

    @ViewBuilder
    private var links: some View {
        let idea = model.idea(for: item)
        let script = model.script(for: item)
        if idea != nil || script != nil || roomDestination != nil {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.sm) { linkButtons(idea: idea, script: script) }
                VStack(alignment: .leading, spacing: Theme.Space.xs) { linkButtons(idea: idea, script: script) }
            }
        }
    }

    /// The card's room, or (for an idea without one) the offer to open one.
    private var roomDestination: StandupDestination? {
        if let room = model.room(for: item) {
            return .room(id: room.id, title: room.title)
        }
        return model.idea(for: item).map { .idea($0) }
    }

    @ViewBuilder
    private func linkButtons(idea: Idea?, script: Script?) -> some View {
        if let roomDestination {
            NavigationLink(value: PipelineRoute.room(roomDestination)) {
                LinkChip(title: "Room", systemImage: "door.left.hand.open")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open the video's room")
        }
        if let idea {
            Button {
                onEditIdea(idea)
            } label: {
                LinkChip(title: "Idea", systemImage: "lightbulb")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Edit the idea: \(idea.title)")
        }
        if let script {
            NavigationLink(value: PipelineRoute.script(script.id)) {
                LinkChip(title: "Script", systemImage: "doc.text")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open the script: \(script.title)")
        }
    }

    private var zoomRoutes: [PipelineRoute] {
        var routes: [PipelineRoute] = []
        if let roomDestination { routes.append(.room(roomDestination)) }
        if let script = model.script(for: item) { routes.append(.script(script.id)) }
        return routes
    }

    // MARK: Moving

    private var otherStages: [PipelineStatus] {
        PipelineStatus.allCases.filter { $0 != item.status }
    }

    @ViewBuilder
    private var moveMenu: some View {
        Menu("Move to…", systemImage: "arrow.left.arrow.right") {
            ForEach(otherStages) { status in
                Button(status.label) { move(to: status) }
            }
        }
        Button(dateActionTitle, systemImage: "calendar") { onEditDate(item) }
        if let roomDestination {
            NavigationLink(value: PipelineRoute.room(roomDestination)) {
                Label("Open Room", systemImage: "door.left.hand.open")
            }
        }
        if let idea = model.idea(for: item) {
            Button("Edit Idea", systemImage: "lightbulb") { onEditIdea(idea) }
        }
    }

    private func move(to status: PipelineStatus) {
        Task { await model.move(item.id, to: status) }
    }
}

/// "Due in 3 days · Thu, Dec 14"; overdue in danger, as everywhere.
/// One zoom source per place the card opens (its room, its script).
private struct CardZoomSources: ViewModifier {
    let routes: [PipelineRoute]

    func body(content: Content) -> some View {
        routes.reduce(AnyView(content)) { view, route in
            AnyView(view.zoomSource(id: route))
        }
    }
}

private struct DueLine: View {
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

/// A small, quiet link inside a card, at least 44 pt tall to tap.
struct LinkChip: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(Theme.Font.caption.weight(.semibold))
            .foregroundStyle(Theme.Palette.text)
            .padding(.horizontal, Theme.Space.md)
            .padding(.vertical, Theme.Space.sm)
            .background(Capsule().fill(Theme.Palette.surfaceRaised))
            .overlay(Capsule().strokeBorder(Theme.Palette.border))
            .frame(minHeight: Theme.Size.minTapTarget)
            .contentShape(Rectangle())
    }
}

#Preview("Pipeline") {
    NavigationStack {
        PipelineView()
            .navigationTitle("Pipeline")
            .navigationBarTitleDisplayMode(.inline)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
