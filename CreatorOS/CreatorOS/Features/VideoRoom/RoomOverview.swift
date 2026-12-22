//
//  RoomOverview.swift
//  CreatorOS
//
//  What ties a room to the rest of the app: the stage strip at the top (tap
//  a stage to move the video; its Pipeline card moves too), the Script
//  section that opens the script editor, and RoomScreen, the one way every
//  tab opens a room.
//

import SwiftUI

// MARK: - Stage strip

/// Idea → Scripted → Filming → Editing → Published. Earlier stages are
/// done (teal), the current one is highlighted, later ones are quiet.
struct StageStrip: View {
    let current: PipelineStatus
    let onMove: (PipelineStatus) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var currentIndex: Int { PipelineStatus.allCases.firstIndex(of: current) ?? 0 }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView(.horizontal) {
            HStack(spacing: Theme.Space.xs) {
                ForEach(Array(PipelineStatus.allCases.enumerated()), id: \.element) { index, stage in
                    Button {
                        onMove(stage)
                    } label: {
                        StageStep(stage: stage, state: state(at: index))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(stage.label)
                    .accessibilityHint(stage == current ? "Current stage" : "Moves the video to \(stage.label)")
                    .accessibilityAddTraits(stage == current ? .isSelected : [])
                    .accessibilityValue(state(at: index) == .done ? "Done" : "")
                    .id(stage)
                }
            }
        }
        .scrollIndicators(.hidden)
        // At large text sizes the strip scrolls; keep the current stage in view.
        .onAppear { proxy.scrollTo(current, anchor: .center) }
        .onChange(of: current) { _, stage in proxy.scrollTo(stage, anchor: .center) }
        }
        .sensoryFeedback(.selection, trigger: current)
        .animation(reduceMotion ? nil : Theme.Motion.snappy, value: current)
    }

    private func state(at index: Int) -> StageStep.State {
        index < currentIndex ? .done : index == currentIndex ? .current : .upcoming
    }
}

private struct StageStep: View {
    enum State { case done, current, upcoming }

    let stage: PipelineStatus
    let state: State

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            if state == .done {
                Image(systemName: "checkmark")
                    .font(Theme.Font.muted.weight(.bold))
                    .accessibilityHidden(true)
            }
            Text(stage.label)
                .font(Theme.Font.caption.weight(state == .current ? .semibold : .regular))
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, Theme.Space.sm)
        .frame(minHeight: Theme.Size.minTapTarget)
        .background(Capsule().fill(state == .current ? Theme.Palette.surfaceRaised : .clear))
        .overlay(Capsule().strokeBorder(state == .current ? Theme.Palette.accent : .clear))
        .contentShape(Capsule())
    }

    private var foreground: Color {
        switch state {
        case .done: Theme.Palette.teal
        case .current: Theme.Palette.text
        case .upcoming: Theme.Palette.textMuted
        }
    }
}

// MARK: - Script

/// Where a room leads inside its own navigation stack.
enum RoomRoute: Hashable {
    case script(Script.ID)
}

/// The room's script: progress at a glance, and a way into the editor
/// (where the Writer works in the margin). Without one, Start Script.
struct RoomScriptSection: View {
    let script: Script?
    var isStarting = false
    var onStart: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            RoomSectionTitle(title: "Script", systemImage: "doc.text")
            if let script {
                NavigationLink(value: RoomRoute.script(script.id)) {
                    HStack(spacing: Theme.Space.sm) {
                        ScriptRow(script: script)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(Theme.Font.caption.weight(.semibold))
                            .foregroundStyle(Theme.Palette.textMuted)
                            .accessibilityHidden(true)
                    }
                    .cardSurface()
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the script. The Writer works in its margin.")
            } else {
                Text("No script for this video yet. Start one and the Writer can help in its margin.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: onStart) {
                    Label("Start Script", systemImage: "doc.badge.plus")
                }
                .buttonStyle(.creatorSecondary)
                .disabled(isStarting)
                .accessibilityHint("Creates this video's script, linked to its card, and opens it")
            }
        }
    }
}

// MARK: - Opening a room from anywhere

/// The room a standup row, reminder, script or pipeline card points at.
struct RoomScreen: View {
    let destination: StandupDestination

    var body: some View {
        switch destination {
        case .room(let id, let title): RoomResearchView(roomID: id, title: title)
        case .idea(let idea): RoomResearchView(idea: idea)
        }
    }
}

#Preview("Stage strip") {
    @Previewable @State var stage = PipelineStatus.filming
    VStack(alignment: .leading, spacing: Theme.Space.lg) {
        StageStrip(current: stage) { stage = $0 }
        RoomScriptSection(script: SampleData.scripts.first)
        RoomScriptSection(script: nil)
    }
    .padding(Theme.Space.base)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
