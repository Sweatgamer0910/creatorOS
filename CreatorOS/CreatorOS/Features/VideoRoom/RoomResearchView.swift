//
//  RoomResearchView.swift
//  CreatorOS
//
//  A video room, answering "what does this video need now?":
//  - the header: the title (tap to rename), the interactive Stage Track
//    and the due date;
//  - one line when a teammate is waiting on the creator, opening a deck;
//  - the sections as rows with a real status each (Brief, Script,
//    Packaging, Shots, Takes, Notes). The one for the video's stage opens
//    in place; the others open on tap;
//  - a quiet row at the end when the team is off on this iPhone;
//  - the next step (NextStep) in a glass bar at the bottom, the room's
//    one amber button, on screen in every stage;
//  - the activity behind a toolbar button, with a dot when it's new.
//  Opened from ideas, scripts, pipeline cards and Home. Teammates propose;
//  the creator accepts, edits or dismisses.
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
    /// The script opened from the room's next step, at a section.
    @State private var writing: ScriptOpening?
    @State private var editingDate: DueDateTarget?
    @State private var deciding: RoomDeciding?
    @State private var isShowingActivity = false
    @State private var isFilming = false
    @State private var isReading = false
    /// The open sections once the creator has opened or closed one; until
    /// then the stage's own section (and the one the room was opened for).
    @State private var opened: Set<RoomSection>?
    @State private var scrollRequest: ScrollRequest?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.localStore) private var store

    /// Takes belong to whoever is using the app: the account, or this
    /// iPhone when signed out (and in previews).
    private var takeLibrary: TakeLibrary { .library(for: store?.owner ?? .device) }
    private var takeCount: Int { model.room.map { takeLibrary.takes(for: $0.id).count } ?? 0 }

    var body: some View {
        content
            .background(Theme.Palette.background)
            .task { await model.load() }
            .reloadsOnStoreChange { await model.load() }
            .onChange(of: TeamDesk.shared.changeCount) {
                Task { await model.load() }
            }
            .toolbar {
                if model.phase == .loaded {
                    ToolbarItem(placement: .topBarTrailing) {
                        RoomActivityButton(hasNew: model.hasNewActivity) { isShowingActivity = true }
                    }
                }
            }
            .sheet(item: $editing) { contribution in
                ProposalEditorSheet.editing(contribution, model: model)
            }
            .sheet(item: $deciding) { deciding in
                RoomDecisionSheet(model: model, target: deciding.target)
            }
            .sheet(isPresented: $isShowingActivity) {
                RoomActivitySheet(items: model.activity, onSeen: model.markActivitySeen)
            }
            .fullScreenCover(isPresented: $isFilming) {
                if let room = model.room {
                    FilmingView(
                        roomID: room.id, script: model.script, library: takeLibrary,
                        onSendCheck: { try await model.sendTakeCheck($0) }
                    )
                }
            }
            .fullScreenCover(isPresented: $isReading) {
                if let script = model.script {
                    TeleprompterView(script: script)
                }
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
            .tabDestination(item: $writing) { opening in
                ScriptEditorView(
                    script: opening.script, startsWriting: true, startSection: opening.section,
                    onSaved: { _ in Task { await model.load() } }
                )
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
            loaded
        }
    }

    private var loaded: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    RoomHeader(model: model, onEditDate: { editingDate = DueDateTarget($0) })
                        .scrollingTitleHeader()
                    if let waiting = model.waiting(takeCount: takeCount) {
                        RoomWaitingLine(waiting: waiting) { deciding = RoomDeciding(target: waiting.target) }
                            .transition(.opacity)
                    }
                    if let failure = model.failure {
                        Label(failure, systemImage: "exclamationmark.triangle")
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.textMuted)
                    }
                    if let facts = model.facts(takeCount: takeCount) {
                        RoomSectionList(facts: facts, isOpen: isOpen, onToggle: toggle) { section in
                            sectionContent(section)
                        }
                    }
                    if !model.availability.isReady {
                        // Once, at the end: rules-based parts keep working.
                        RoomTeamOffRow(availability: model.availability)
                    }
                }
                .padding(Theme.Space.base)
                .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.contributions)
                .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: opened)
            }
            .scrollingNavigationTitle("Video Room", title: model.title)
            .studioBottomBar {
                RoomNextStepBar(
                    step: model.nextStep(takeCount: takeCount),
                    isWorking: model.isStartingScript,
                    onTake: take
                )
            }
            .onAppear {
                // Opened for one step: start at the part where it happens.
                if focus == .shots { proxy.scrollTo(RoomSection.shots, anchor: .top) }
            }
            .onChange(of: scrollRequest) { _, request in
                guard let request else { return }
                withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
                    proxy.scrollTo(request.section, anchor: .top)
                }
            }
        }
    }

    @ViewBuilder
    private func sectionContent(_ section: RoomSection) -> some View {
        switch section {
        case .brief:
            BriefSection(model: model, onEdit: { editing = $0 })
        case .script:
            RoomScriptSection(script: model.script, isStarting: model.isStartingScript) {
                take(.startScript)
            }
        case .packaging:
            PackagingSection(model: model, onEdit: { editing = $0 })
        case .shots:
            ShotsSection(model: model, onEdit: { editing = $0 })
        case .takes:
            TakesSection(
                model: model, library: takeLibrary,
                onFilm: { isFilming = true }, onRead: { isReading = true }
            )
        case .notes:
            ResearchNotesSection(model: model)
        }
    }

    // MARK: Sections open and closed

    private var defaultOpen: Set<RoomSection> {
        var open: Set<RoomSection> = []
        if let current = model.currentSection(takeCount: takeCount) { open.insert(current) }
        if focus == .shots { open.insert(.shots) }
        return open
    }

    private func isOpen(_ section: RoomSection) -> Bool {
        (opened ?? defaultOpen).contains(section)
    }

    private func toggle(_ section: RoomSection) {
        var open = opened ?? defaultOpen
        if open.contains(section) { open.remove(section) } else { open.insert(section) }
        opened = open
    }

    /// Opens a section and brings it to the top.
    private func show(_ section: RoomSection) {
        var open = opened ?? defaultOpen
        open.insert(section)
        opened = open
        scrollRequest = ScrollRequest(section: section)
    }

    // MARK: The next step

    private func take(_ step: NextStep) {
        switch step {
        case .startScript:
            Task {
                if let script = await model.startScript() {
                    writing = ScriptOpening(script: script, section: ScriptSection.allCases[0])
                }
            }
        case .finish(let section):
            if let script = model.script { writing = ScriptOpening(script: script, section: section) }
        case .planShots:
            show(.shots)
        case .startFilming:
            isFilming = true
        case .moveToEditing:
            Task { await model.moveStage(to: .editing) }
        case .markPublished:
            Task { await model.moveStage(to: .published) }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

/// A script opened from the room, with the cursor in one section.
private struct ScriptOpening: Hashable {
    let script: Script
    let section: ScriptSection
}

/// "Scroll to this section", once per request (asking twice still scrolls).
private struct ScrollRequest: Equatable {
    let section: RoomSection
    let id = UUID()
}

/// The room in outline: the header (title and Stage Track, all `border`
/// while redacted) and the section rows.
private struct RoomSkeleton: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                VStack(alignment: .leading, spacing: Theme.Space.md) {
                    Text(SkeletonData.line)
                        .font(Theme.Font.h1)
                        .foregroundStyle(Theme.Palette.text)
                    StageTrack(stage: .idea)
                }
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    ForEach(RoomSection.allCases) { section in
                        Text(section.title)
                            .font(Theme.Font.h3)
                            .foregroundStyle(Theme.Palette.text)
                            .frame(minHeight: Theme.Size.minTapTarget)
                    }
                }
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
            if let stage = model.room?.stage {
                StageTrack(stage: stage) { next in
                    Task { await model.moveStage(to: next) }
                }
            }
            if let card = model.card {
                RoomDueDate(card: card) { onEditDate(card) }
            }
            if let room = model.room {
                PendingSyncBadge(kind: .room, id: room.id)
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
                // The room's next-step bar has the amber.
                Button("Ask the Researcher for a Brief", action: model.askForBrief)
                    .buttonStyle(.creatorSecondary)
            }
            // Plain text and a button, not a card: nothing here is tappable
            // except the button itself.
        } else {
            Text("No brief yet. The Researcher drafts one when the team is on; everything else in the room works without it.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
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
            // The creator's own words now: New York.
            Text(text)
                .font(Theme.Font.writing)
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

#Preview("Team off") {
    NavigationStack {
        RoomResearchView(idea: SampleData.ideas[1])
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, UnavailableTeamEngine(availability: .appleIntelligenceOff))
    .preferredColorScheme(.dark)
}

#Preview("Editing") {
    NavigationStack {
        RoomResearchView(roomID: "r2", title: "Thumbnail teardown")
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
