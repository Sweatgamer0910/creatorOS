//
//  RoomOutlineViews.swift
//  CreatorOS
//
//  The Video Room's frame (prompt 56): its sections as rows with a real
//  status each, opening in place; the one line for a teammate waiting on
//  the creator, which opens a ProposalDeck; the next-step bar in glass
//  with the room's one amber button; a quiet row when the team is off;
//  and the room's activity behind a toolbar button.
//

import SwiftUI

// MARK: - Sections

/// The six sections as rows on the background, with hairlines between
/// them. An open row shows its section right under it.
struct RoomSectionList<Content: View>: View {
    let facts: RoomOutline.Facts
    let isOpen: (RoomSection) -> Bool
    let onToggle: (RoomSection) -> Void
    @ViewBuilder let content: (RoomSection) -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(RoomSection.allCases) { section in
                if section != RoomSection.allCases.first {
                    Rectangle()
                        .fill(Theme.Palette.border)
                        .frame(height: Theme.Stroke.hairline)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    RoomSectionRow(
                        section: section,
                        status: RoomOutline.status(of: section, facts),
                        isOpen: isOpen(section),
                        onToggle: { onToggle(section) }
                    )
                    if isOpen(section) {
                        content(section)
                            .padding(.bottom, Theme.Space.lg)
                            .transition(.opacity)
                    }
                }
                .id(section)
            }
        }
    }
}

private struct RoomSectionRow: View {
    let section: RoomSection
    let status: RoomOutline.Status
    let isOpen: Bool
    let onToggle: () -> Void

    @ScaledMetric(relativeTo: .headline) private var symbolWidth = Theme.Size.rowSymbol

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                Image(systemName: section.systemImage)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(width: symbolWidth)
                    .accessibilityHidden(true)
                // Title and status side by side; stacked at large sizes.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                        title
                        Spacer(minLength: Theme.Space.sm)
                        statusLabel
                    }
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        title
                        statusLabel
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: "chevron.right")
                    .font(Theme.Font.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textMuted)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.vertical, Theme.Space.md)
            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(section.title), \(status.text)")
        .accessibilityValue(isOpen ? "Open" : "Closed")
        .accessibilityHint(isOpen ? "Hides this section" : "Shows this section")
        .accessibilityAddTraits([.isHeader, .isButton])
    }

    private var title: some View {
        Text(section.title)
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.text)
    }

    @ViewBuilder
    private var statusLabel: some View {
        if status.isDone {
            Label(status.text, systemImage: "checkmark.circle.fill")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.teal)
        } else {
            Text(status.text)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
    }
}

// MARK: - Waiting on you

/// "The Packager has 5 titles for you": one line, opening the deck.
struct RoomWaitingLine: View {
    let waiting: RoomOutline.Waiting
    let onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onOpen) {
            // At accessibility sizes the glyph sits above the words, so the
            // sentence keeps the full width.
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.sm))
                : AnyLayout(HStackLayout(spacing: Theme.Space.sm))
            layout {
                TeammateGlyph(teammate: waiting.teammate)
                Text(waiting.text)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !typeSize.isAccessibilitySize {
                    Spacer(minLength: Theme.Space.sm)
                    Image(systemName: "chevron.right")
                        .font(Theme.Font.caption.weight(.semibold))
                        .foregroundStyle(Theme.Palette.textMuted)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .leading)
            .cardSurface(padding: Theme.Space.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(waiting.count == 1 ? "Shows it" : "Shows them one at a time")
    }
}

/// Which decision the deck sheet shows.
struct RoomDeciding: Identifiable, Hashable {
    let target: ContributionTarget
    var id: String { target.rawValue }
}

/// The proposals behind the waiting line, one at a time. Accepting does
/// what the section would; Skip can be undone for a few seconds.
struct RoomDecisionSheet: View {
    let model: RoomResearchModel
    let target: ContributionTarget

    @State private var editing: Contribution?
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss

    private var items: [Contribution] { model.proposals(for: target) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    deck
                }
                .padding(Theme.Space.base)
            }
            .studioSheet(.half)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $editing) { contribution in
                ProposalEditorSheet.editing(contribution, model: model)
            }
            .alert("Couldn't save", isPresented: isShowingError, presenting: errorMessage) { _ in
                Button("OK", role: .cancel) {}
            } message: { message in
                Text(message)
            }
        }
    }

    @ViewBuilder
    private var deck: some View {
        if items.isEmpty {
            SkipUndo(model: model, target: target, text: "Skipped.")
            EmptyStateView(
                systemImage: "checkmark.circle",
                title: "Nothing left to decide",
                message: "What you kept is in the room."
            )
        } else {
            ProposalDeck(
                items: items,
                noun: noun,
                primaryTitle: primaryTitle,
                compareText: compareText,
                onPrimary: accept,
                onEdit: { editing = $0 },
                onSkip: { model.skip($0) },
                undo: undo
            ) { (proposal: Contribution) in
                ProposalPage(contribution: proposal, isSample: model.usesSampleAnswers)
            }
        }
    }

    private var undo: (text: String, action: () -> Void)? {
        guard model.skipped?.target == target else { return nil }
        return (text: "Skipped.", action: { model.undoSkip() })
    }

    private var title: String {
        switch target {
        case .brief: "Brief"
        case .titleOptions: "Titles"
        case .thumbnail: "Thumbnail Brief"
        case .shotList: "Shots"
        default: target.label
        }
    }

    private var noun: String {
        switch target {
        case .brief: "brief"
        case .titleOptions: "title"
        case .thumbnail: "thumbnail brief"
        case .shotList: "shot list"
        default: "proposal"
        }
    }

    private var primaryTitle: String {
        switch target {
        case .brief: "Use This Brief"
        case .titleOptions: "Keep"
        case .thumbnail: "Use This Brief"
        case .shotList: "Add Shots"
        default: "Accept"
        }
    }

    private func compareText(_ contribution: Contribution) -> String {
        target == .titleOptions ? PackagingText.title(from: contribution.body) : contribution.body
    }

    private func accept(_ contribution: Contribution) {
        Task {
            do {
                try await model.acceptDecision(contribution)
            } catch {
                errorMessage = ChannelMemoryModel.message(for: error)
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }
}

// MARK: - Next step

/// The room's one amber button, from NextStep, floating in glass at the
/// bottom so it's on screen in every stage without scrolling.
struct RoomNextStepBar: View {
    let step: NextStep?
    let isWorking: Bool
    let onTake: (NextStep) -> Void

    var body: some View {
        Group {
            if let step {
                Button {
                    onTake(step)
                } label: {
                    Label(step.title, systemImage: step.systemImage)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .disabled(isWorking)
                .accessibilityHint(step.hint)
            } else {
                Label("Published. Nothing left to do here.", systemImage: "checkmark.circle.fill")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.teal)
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
            }
        }
        .padding(Theme.Space.sm)
        .studioGlass(in: RoundedRectangle(cornerRadius: Theme.Radius.xl))
        .padding(.horizontal, Theme.Space.base)
        .padding(.bottom, Theme.Space.sm)
    }
}

// MARK: - The team is off

/// Once, at the end of the room: the team can't draft here. Everything
/// rules-based above keeps working.
struct RoomTeamOffRow: View {
    let availability: TeamAvailability

    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
            Image(systemName: "person.2.slash")
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(availability == .modelNotReady ? "The team is almost ready" : "The team is off on this iPhone")
                    .font(Theme.Font.body.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                Text(availability.explanation)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if availability == .appleIntelligenceOff {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.creatorQuiet)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Activity

/// The toolbar's Activity button, with a dot when something happened
/// since the creator last looked.
struct RoomActivityButton: View {
    let hasNew: Bool
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            Image(systemName: "clock")
                .overlay(alignment: .topTrailing) {
                    if hasNew {
                        Circle()
                            .fill(.tint)
                            .frame(width: Theme.Size.newDot, height: Theme.Size.newDot)
                            .offset(x: Theme.Size.newDot / 2, y: -Theme.Size.newDot / 2)
                    }
                }
        }
        .accessibilityLabel("Activity")
        .accessibilityValue(hasNew ? "Something new" : "")
    }
}

/// Who did what in the room, newest first.
struct RoomActivitySheet: View {
    let items: [RoomResearchModel.ActivityItem]
    let onSeen: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    EmptyStateView(
                        systemImage: "clock",
                        title: "Nothing yet",
                        message: "What the team does in this room shows up here."
                    )
                } else {
                    List(items) { item in
                        RoomActivityRow(item: item)
                            .listRowBackground(Color.clear)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .studioSheet(.half)
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear(perform: onSeen)
    }
}

private struct RoomActivityRow: View {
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

#Preview("Next-step bar") {
    VStack(spacing: Theme.Space.lg) {
        RoomNextStepBar(step: .finish(.intro), isWorking: false) { _ in }
        RoomNextStepBar(step: .startFilming, isWorking: false) { _ in }
        RoomNextStepBar(step: nil, isWorking: false) { _ in }
        RoomTeamOffRow(availability: .appleIntelligenceOff)
            .padding(Theme.Space.base)
    }
    .frame(maxHeight: .infinity)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
