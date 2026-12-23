//
//  RoomOverview.swift
//  CreatorOS
//
//  What ties a room to the rest of the app: the Script section that opens
//  the script editor, and RoomScreen, the one way every tab opens a room.
//  (The stage at the top of a room is the interactive StageTrack.)
//

import SwiftUI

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
    /// Where to open the room (Home's next step), or at the top.
    var focus: RoomFocus?

    var body: some View {
        switch destination {
        case .room(let id, let title): RoomResearchView(roomID: id, title: title, focus: focus)
        case .idea(let idea): RoomResearchView(idea: idea, focus: focus)
        }
    }
}

#Preview("Script section") {
    VStack(alignment: .leading, spacing: Theme.Space.lg) {
        RoomScriptSection(script: SampleData.scripts.first)
        RoomScriptSection(script: nil)
    }
    .padding(Theme.Space.base)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
