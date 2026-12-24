//
//  RoomResearchView.swift
//  CreatorOS
//
//  A video room: the title and stage strip, then Brief, research notes,
//  Script, Packaging, Shot list and filming, and the room's activity.
//  Opened from ideas, scripts, pipeline cards and Home. Teammates propose;
//  the creator accepts, edits or dismisses, and accepting the brief hands
//  it to the Writer.
//

import SwiftUI

/// A part of the room to open at, for a step that happens there.
enum RoomFocus: Hashable {
    /// The shot list (Home's "Plan the Shots").
    case shots
}

struct RoomResearchView: View {
    let source: RoomResearchModel.Source
    var focus: RoomFocus?

    init(idea: Idea, focus: RoomFocus? = nil) {
        source = .idea(idea)
        self.focus = focus
    }

    /// Opens a room directly (from Home's standup or a reminder).
    init(roomID: VideoRoom.ID, title: String, focus: RoomFocus? = nil) {
        source = .room(id: roomID, title: title)
        self.focus = focus
    }

    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @State private var model: RoomResearchModel?

    var body: some View {
        Group {
            if let model {
                RoomResearchContent(model: model, focus: focus)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .navigationTitle("Video Room")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if model == nil {
                model = RoomResearchModel(source: source, api: api, engine: engine)
            }
        }
    }
}

private struct RoomResearchContent: View {
    @Bindable var model: RoomResearchModel
    let focus: RoomFocus?
    @State private var editing: Contribution?
    /// A script just started here, opened with the cursor in the hook.
    @State private var startedScript: Script?
    @State private var editingDate: DueDateTarget?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .background(Theme.Palette.background)
            .task { await model.load() }
            .reloadsOnStoreChange { await model.load() }
            .onChange(of: TeamDesk.shared.changeCount) {
                Task { await model.load() }
            }
            .sheet(item: $editing) { contribution in
                ProposalEditorSheet.editing(contribution, model: model)
            }
            .navigationDestination(for: RoomRoute.self) { route in
                switch route {
                case .script:
                    if let script = model.script {
                        ScriptEditorView(script: script, onSaved: { _ in Task { await model.load() } })
                    }
                }
            }
            .dueDateSheet(item: $editingDate) { _ in Task { await model.load() } }
            .tabDestination(item: $startedScript) { script in
                ScriptEditorView(script: script, startsWriting: true, onSaved: { _ in Task { await model.load() } })
            }
            .alert("Something went wrong", isPresented: isShowingError, presenting: model.errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            RoomSkeleton()
                .skeleton(cachedIn: .room, label: "Loading the video's room")
        case .failed(let message):
            EmptyStateView(
                systemImage: "exclamationmark.icloud",
                title: "The room didn't load",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
            .frame(maxHeight: .infinity)
        case .noRoom:
            EmptyStateView(
                systemImage: "door.left.hand.open",
                title: "This idea doesn't have a room yet",
                message: "A room is where the team works on one video. Open one and the Researcher will draft a first brief.",
                actionTitle: "Open a Room",
                action: { Task { await model.openRoom() } }
            )
            .frame(maxHeight: .infinity)
        case .loaded:
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Space.xl) {
                        RoomHeader(model: model, onEditDate: { editingDate = DueDateTarget($0) })
                            .scrollingTitleHeader()
                        if !model.availability.isReady {
                            // Once for the whole room, in place of every
                            // teammate's controls. Rules-based parts (the
                            // filming checklist) keep working below.
                            TeamUnavailableView(availability: model.availability)
                        }
                        BriefSection(model: model, onEdit: { editing = $0 })
                        ResearchNotesSection(model: model)
                        RoomScriptSection(script: model.script, isStarting: model.isStartingScript) {
                            Task { startedScript = await model.startScript() }
                        }
                        PackagingSection(model: model, onEdit: { editing = $0 })
                        FilmingSection(model: model, onEdit: { editing = $0 })
                            .id(RoomFocus.shots)
                        ActivitySection(items: model.activity)
                    }
                    .padding(Theme.Space.base)
                    .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.contributions)
                }
                .scrollingNavigationTitle("Video Room", title: model.title)
                .onAppear {
                    // Opened for one step: start at the part where it happens.
                    if let focus { proxy.scrollTo(focus, anchor: .top) }
                }
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

/// The room in outline: the header (title and Stage Track, all `border`
/// while redacted) and the brief, notes and script sections.
private struct RoomSkeleton: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                VStack(alignment: .leading, spacing: Theme.Space.md) {
                    Text(SkeletonData.line)
                        .font(Theme.Font.h1)
                        .foregroundStyle(Theme.Palette.text)
                    StageTrack(stage: .idea)
                }
                SkeletonCard(lines: 4)
                SkeletonCard(lines: 3)
                SkeletonCard(lines: 2)
            }
            .padding(Theme.Space.base)
        }
        .scrollDisabled(true)
    }
}

private struct RoomHeader: View {
    let model: RoomResearchModel
    let onEditDate: (ContentItem) -> Void

    @State private var isRenaming = false
    @State private var newTitle = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            // The video's name, edited here: the room is its one home.
            Button {
                newTitle = model.title
                isRenaming = true
            } label: {
                Text(model.title)
                    .font(Theme.Font.h1)
                    .foregroundStyle(Theme.Palette.text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(model.room == nil)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint("Renames the video")
            .alert("Rename Video", isPresented: $isRenaming) {
                TextField("Title", text: $newTitle)
                Button("Cancel", role: .cancel) {}
                Button("Rename") { rename() }
                    .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } message: {
                Text("The idea gets the new name too.")
            }
            if let card = model.card {
                RoomDueDate(card: card) { onEditDate(card) }
            }
            if let room = model.room {
                PendingSyncBadge(kind: .room, id: room.id)
            }
            if let stage = model.room?.stage {
                StageTrack(stage: stage) { next in
                    Task { await model.moveStage(to: next) }
                }
            }
        }
    }
}

extension RoomHeader {
    fileprivate func rename() {
        let title = newTitle
        Task {
            do {
                try await model.rename(to: title)
            } catch {
                model.errorMessage = ChannelMemoryModel.message(for: error)
            }
        }
    }
}

/// The video's due date under the room's title, tappable to change it;
/// "Set Due Date" when its card has none.
private struct RoomDueDate: View {
    let card: ContentItem
    let onEdit: () -> Void

    var body: some View {
        Button(action: onEdit) {
            Group {
                if let due = card.dueDate {
                    let isOverdue = card.status != .published && DueDate.isOverdue(due)
                    Label {
                        Text("\(DueDate.relative(due)) · \(due.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))")
                    } icon: {
                        Image(systemName: isOverdue ? "exclamationmark.circle" : "calendar")
                    }
                    .foregroundStyle(isOverdue ? Theme.Palette.danger : Theme.Palette.textMuted)
                } else {
                    Label("Set Due Date", systemImage: "calendar.badge.plus")
                        .foregroundStyle(Theme.Palette.text)
                }
            }
            .font(Theme.Font.body)
            .frame(minHeight: Theme.Size.minTapTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(card.dueDate == nil ? "Gives this video a due date" : "Changes the due date")
    }
}

// MARK: - Brief

private struct BriefSection: View {
    let model: RoomResearchModel
    let onEdit: (Contribution) -> Void

    private var isDraftingBrief: Bool { model.work?.job == .research(.brief) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            RoomSectionTitle(title: "Brief", systemImage: "doc.plaintext")
            if let work = model.work, work.job == .research(.brief) {
                TeammateWorking(work: work)
            }
            ForEach(model.briefProposals) { proposal in
                ContributionCard(
                    contribution: proposal,
                    isSample: model.usesSampleAnswers,
                    onAccept: { accept(proposal) },
                    onEdit: { onEdit(proposal) },
                    onDismiss: { model.skip(proposal) }
                )
            }
            SkipUndo(model: model, target: .brief, text: "Brief dismissed.")
            if let brief = model.room?.brief, !brief.isEmpty {
                CurrentBrief(text: brief)
            } else if model.briefProposals.isEmpty && !isDraftingBrief {
                askForBrief
            }
            if let failure = model.failure {
                Label(failure, systemImage: "exclamationmark.triangle")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
    }

    @ViewBuilder
    private var askForBrief: some View {
        if model.availability.isReady {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("No brief yet. The Researcher can draft one from the idea, your Channel Memory and the videos you've already published.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Ask the Researcher for a Brief", action: model.askForBrief)
                    .buttonStyle(PrimaryButtonStyle())
            }
            .cardSurface()
        }
    }

    private func accept(_ proposal: Contribution) {
        Task {
            do {
                try await model.accept(proposal)
            } catch {
                model.errorMessage = ChannelMemoryModel.message(for: error)
            }
        }
    }
}

/// The accepted brief: the creator's now, so no teammate label.
private struct CurrentBrief: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Label("Your brief. The Writer works from this.", systemImage: "checkmark.circle")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.teal)
            Text(text)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

/// "Researcher is drafting the brief…" with the text arriving line by line.
struct TeammateWorking: View {
    let work: TeamDesk.Work

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            TeammatePresence(teammate: work.teammate, activity: work.job.activity, target: work.job.presenceTarget)
            if let partial = work.partial, let kind = partial.kind, let confidence = partial.confidence {
                InsightBadge(kind: kind, confidence: confidence)
            }
            if let body = work.partial?.body, !body.isEmpty {
                StreamingText(text: body)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

// MARK: - Research notes

private struct ResearchNotesSection: View {
    let model: RoomResearchModel

    private var notes: [ResearchNote] { model.room?.researchNotes ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            RoomSectionTitle(title: "Research notes", systemImage: "tray.full")
            if notes.isEmpty {
                Text("Share a link or some text to CreatorOS from YouTube or Safari and it lands here. The Researcher reads the text you share. It never opens links or browses the web.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(notes) { ResearchNoteRow(note: $0) }
                summary
            }
        }
    }

    @ViewBuilder
    private var summary: some View {
        if let work = model.work, work.job == .research(.summarizeNotes) {
            TeammateWorking(work: work)
        } else if let summary = model.latestSummary {
            ContributionCard(
                contribution: summary,
                isSample: model.usesSampleAnswers,
                acceptTitle: "Got It",
                allowsEdit: false,
                onAccept: { Task { await model.decide(summary, status: .accepted) } },
                onDismiss: { Task { await model.decide(summary, status: .dismissed) } }
            )
        } else if model.availability.isReady {
            Button("Summarize the Notes", systemImage: Teammate.researcher.systemImage, action: model.summarizeNotes)
                .buttonStyle(SecondaryButtonStyle())
        }
    }
}

private struct ResearchNoteRow: View {
    let note: ResearchNote

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if !note.text.isEmpty {
                Text(note.text)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let link = note.link {
                Link(destination: link) {
                    Label(link.host() ?? link.absoluteString, systemImage: "link")
                        .font(Theme.Font.caption)
                        .frame(minHeight: Theme.Size.minTapTarget)
                }
                .accessibilityHint("Opens in Safari")
            }
            Text("Saved \(note.addedAt, format: .dateTime.month().day())")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

// MARK: - Activity

private struct ActivitySection: View {
    let items: [RoomResearchModel.ActivityItem]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            RoomSectionTitle(title: "Activity", systemImage: "clock")
            if items.isEmpty {
                Text("Nothing yet. What the team does in this room shows up here.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
            } else {
                ForEach(items) { ActivityRow(item: $0) }
            }
        }
    }
}

private struct ActivityRow: View {
    let item: RoomResearchModel.ActivityItem

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
            Image(systemName: item.isHandoff ? "arrow.right.circle" : item.teammate.systemImage)
                .foregroundStyle(item.teammate.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(item.text)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.date, format: .relative(presentation: .named))
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct RoomSectionTitle: View {
    let title: String
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.text)
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview("Room with notes") {
    NavigationStack {
        RoomResearchView(idea: SampleData.ideas[1])
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .milliseconds(30)))
    .preferredColorScheme(.dark)
}

#Preview("Brief accepted") {
    NavigationStack {
        RoomResearchView(idea: SampleData.ideas[0])
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
