//
//  HomeHero.swift
//  CreatorOS
//
//  Home's one answer to "What should I do next?": the next video, large,
//  with its Stage Track, when it's due, and one amber button for its next
//  real step (NextStep). Tapping the video opens its room; the button goes
//  straight to the step. With nothing in progress, the hero is quick
//  capture instead.
//

import SwiftUI

/// Where Home pushes. The standup rows push `StandupDestination` as before.
enum HomeRoute: Hashable {
    /// A video's room, opened at a part of it.
    case room(StandupDestination, RoomFocus?)
    /// The script editor with the cursor in a section.
    case script(Script, ScriptSection)
    /// The full Ready to Film screen.
    case buffer
    /// Every standup row.
    case standup
    /// The channel's numbers in full.
    case channel
}

struct HomeHero: View {
    let video: NextStep.Video
    let step: NextStep?
    let isWorking: Bool
    let onStep: (NextStep) -> Void
    let onEditDate: (ContentItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            if let destination = video.destination {
                NavigationLink(value: HomeRoute.room(destination, nil)) {
                    summary
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the video's room")
                .zoomSource(id: HomeRoute.room(destination, nil))
            } else {
                summary
            }
            actions
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(video.title)
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            StageTrack(stage: video.stage, size: .regular)
            HeroDueLine(due: video.dueDate)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let due = video.dueDate.map { DueDate.isOverdue($0) ? "Overdue, \(DueDate.relative($0))" : "Due \(DueDate.relative($0))" }
            ?? "No due date"
        return "Next video: \(video.title). \(video.stage.label). \(due)"
    }

    /// Side by side; stacked at accessibility sizes so the step's title
    /// never breaks mid-word.
    private var actions: some View {
        AdaptiveHStack(spacing: Theme.Space.sm) {
            if let step {
                Button {
                    onStep(step)
                } label: {
                    Group {
                        if isWorking {
                            ProgressView()
                        } else {
                            Label(step.title, systemImage: step.systemImage)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .disabled(isWorking)
                .accessibilityLabel(step.title)
                .accessibilityHint(step.hint)
            }
            if let item = video.item {
                Button {
                    onEditDate(item)
                } label: {
                    Image(systemName: item.dueDate == nil ? "calendar.badge.plus" : "calendar")
                }
                .buttonStyle(.creatorSecondary)
                .fixedSize()
                .accessibilityLabel(item.dueDate == nil ? "Set Due Date" : "Change Due Date")
            }
        }
    }
}

/// "Due in 3 days · Fri, Dec 25", red once overdue.
private struct HeroDueLine: View {
    let due: Date?

    var body: some View {
        if let due {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.sm) { parts(due) }
                VStack(alignment: .leading, spacing: Theme.Space.xs) { parts(due) }
            }
        } else {
            Text("No due date")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
        }
    }

    @ViewBuilder
    private func parts(_ due: Date) -> some View {
        Label(DueDate.relative(due), systemImage: DueDate.isOverdue(due) ? "exclamationmark.circle" : "calendar")
            .font(Theme.Font.body.weight(.medium))
            .foregroundStyle(DueDate.isOverdue(due) ? Theme.Palette.danger : Theme.Palette.text)
        Text(due.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.textMuted)
    }
}

// MARK: - Nothing in progress

/// The hero with nothing made yet: one question and a place to answer it.
struct QuickCaptureHero: View {
    let isSaving: Bool
    let onSave: (String) async -> Bool

    @State private var title = ""
    @FocusState private var isFocused: Bool

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSaving
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text("What's your next video about?")
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            // The creator's own words, so New York.
            TextField("A working title or a rough idea", text: $title, axis: .vertical)
                .font(Theme.Font.writing)
                .foregroundStyle(Theme.Palette.text)
                .lineLimit(1...4)
                .focused($isFocused)
                .submitLabel(.done)
                .onSubmit(save)
                .padding(Theme.Space.md)
                .frame(minHeight: Theme.Size.minTapTarget)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.Palette.background))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md).stroke(Theme.Palette.border, lineWidth: Theme.Stroke.hairline))
            Button(action: save) {
                Group {
                    if isSaving {
                        ProgressView()
                    } else {
                        Label("Save Idea", systemImage: "lightbulb")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.creatorPrimary)
            .disabled(!canSave)
            .accessibilityLabel("Save Idea")
            Text("It goes to Idea Lab and comes back here with its first step.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func save() {
        guard canSave else { return }
        let text = title
        Task {
            if await onSave(text) {
                title = ""
                isFocused = false
            }
        }
    }
}

#Preview("Hero") {
    let videos = NextStep.videos(pipeline: SampleData.pipeline, rooms: SampleData.rooms, scripts: SampleData.scripts, ideas: SampleData.ideas)
    let video = NextStep.pick(videos) ?? videos[0]
    NavigationStack {
        ScrollView {
            VStack(spacing: Theme.Space.base) {
                HomeHero(
                    video: video, step: NextStep.step(for: video, takeCount: 0),
                    isWorking: false, onStep: { _ in }, onEditDate: { _ in }
                )
                QuickCaptureHero(isSaving: false) { _ in true }
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
    }
    .preferredColorScheme(.dark)
}
