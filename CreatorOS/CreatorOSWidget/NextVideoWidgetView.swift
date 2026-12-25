//
//  NextVideoWidgetView.swift
//  CreatorOSWidget
//
//  "Next video" in every size: the title, its Stage Track, when it's due
//  and the next step. Tapping opens the video's room. The medium size adds
//  Add Idea, which opens quick capture.
//
//  Readable without color: tinted and clear Home Screens (accented) and
//  the Lock Screen (vibrant) render everything in one or two tones, so the
//  track marks the current stage by height, not only by amber, and the
//  overdue line says "overdue" in words.
//

import SwiftUI
import WidgetKit

struct NextVideoWidgetView: View {
    let entry: CreatorEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .widgetURL(link)
            .previewingWithoutColor(entry.previewsWithoutColor)
    }

    @ViewBuilder private var content: some View {
        switch entry.state {
        case .unavailable:
            WidgetMessage(
                title: "Not on this iPhone yet",
                message: "Widgets arrive here in a later CreatorOS update."
            )
        case .waitingForApp:
            WidgetMessage(title: "Open CreatorOS", message: "Open the app once to load your next video.")
        case .ready(let snapshot):
            switch family {
            case .accessoryRectangular:
                RectangularView(snapshot: snapshot, now: entry.date)
            case .accessoryInline:
                Text(WidgetDue.inline(snapshot.video, now: entry.date))
            case .systemMedium:
                MediumView(snapshot: snapshot, now: entry.date)
            default:
                SmallView(snapshot: snapshot, now: entry.date)
            }
        }
    }

    private var link: URL {
        if case .ready(let snapshot) = entry.state { return snapshot.link }
        return WidgetLink.url(.home)
    }
}

// MARK: - Home Screen

private struct SmallView: View {
    let snapshot: WidgetSnapshot
    let now: Date
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if let video = snapshot.video {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                VideoTitle(title: video.title, lines: dynamicTypeSize.isAccessibilitySize ? 2 : 3)
                Spacer(minLength: 0)
                WidgetStageTrack(stage: video.stage)
                DueLine(dueDate: video.dueDate, now: now, source: snapshot.source)
                // At accessibility sizes the step doesn't fit; the room has it.
                if !dynamicTypeSize.isAccessibilitySize, let step = video.nextStep {
                    NextStepLine(step: step, systemImage: video.nextStepSymbol)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens the video's room")
        } else {
            NothingInProgress(source: snapshot.source)
        }
    }
}

private struct MediumView: View {
    let snapshot: WidgetSnapshot
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.base) {
            if let video = snapshot.video {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    VideoTitle(title: video.title, lines: 2)
                    Spacer(minLength: 0)
                    WidgetStageTrack(stage: video.stage, showsName: true)
                    DueLine(dueDate: video.dueDate, now: now, source: snapshot.source)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens the video's room")
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    if let step = video.nextStep {
                        Text("Next")
                            .font(Theme.Font.muted)
                            .foregroundStyle(Theme.Palette.textMuted)
                        NextStepLine(step: step, systemImage: video.nextStepSymbol, isProminent: true)
                    }
                    Spacer(minLength: 0)
                    AddIdeaButton()
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .fixedSize(horizontal: true, vertical: false)
            } else {
                NothingInProgress(source: snapshot.source)
                AddIdeaButton()
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
    }
}

/// The medium widget's one primary action: opens quick capture.
private struct AddIdeaButton: View {
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        Link(destination: WidgetLink.url(.capture)) {
            Label("Add Idea", systemImage: "plus")
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(renderingMode == .fullColor ? Theme.Palette.onAccent : Theme.Palette.text)
                .lineLimit(1)
                .padding(.horizontal, Theme.Space.md)
                .frame(minHeight: Theme.Size.minTapTarget)
                .background { background }
        }
        .accessibilityHint("Opens quick capture in CreatorOS")
    }

    /// Amber in full color. Without color a filled capsule would swallow
    /// its label, so it's an outline in the accent tone instead.
    @ViewBuilder private var background: some View {
        if renderingMode == .fullColor {
            Capsule().fill(Theme.Palette.accent)
        } else {
            Capsule().strokeBorder(Theme.Palette.text, lineWidth: Theme.Stroke.hairline * 2).widgetAccentable()
        }
    }
}

private struct VideoTitle: View {
    let title: String
    let lines: Int

    var body: some View {
        Text(title)
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.text)
            .lineLimit(lines)
            .minimumScaleFactor(0.85)
            .widgetAccentable()
    }
}

/// "Due tomorrow", in red words when overdue, with whose video it is.
private struct DueLine: View {
    let dueDate: Date?
    let now: Date
    let source: WidgetSnapshot.Source

    var body: some View {
        let isOverdue = WidgetDue.isOverdue(dueDate, now: now)
        HStack(spacing: Theme.Space.xs) {
            if isOverdue {
                Image(systemName: "exclamationmark.circle.fill")
                    .accessibilityHidden(true)
            }
            Text(WidgetDue.text(dueDate, now: now))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            SourceTag(source: source)
        }
        .font(Theme.Font.caption.weight(.semibold))
        .foregroundStyle(isOverdue ? Theme.Palette.danger : (dueDate == nil ? Theme.Palette.textMuted : Theme.Palette.text))
    }
}

private struct NextStepLine: View {
    let step: String
    let systemImage: String?
    var isProminent = false

    var body: some View {
        Label {
            Text(step)
                .lineLimit(isProminent ? 2 : 1)
                .minimumScaleFactor(0.85)
        } icon: {
            Image(systemName: systemImage ?? "arrow.right")
        }
        .font(isProminent ? Theme.Font.body.weight(.semibold) : Theme.Font.muted)
        .foregroundStyle(isProminent ? Theme.Palette.text : Theme.Palette.textMuted)
        .accessibilityLabel("Next step: \(step)")
    }
}

/// "Sample" or "This iPhone", so nobody mistakes either for their account.
private struct SourceTag: View {
    let source: WidgetSnapshot.Source

    var body: some View {
        switch source {
        case .account:
            EmptyView()
        case .device:
            Image(systemName: "iphone")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityLabel("Kept on this iPhone, not signed in")
        case .sample:
            Text("Sample")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityLabel("Sample video")
        }
    }
}

private struct NothingInProgress: View {
    let source: WidgetSnapshot.Source

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Nothing in progress")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .widgetAccentable()
            Text("Tap to save your next video idea.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            Spacer(minLength: 0)
            SourceTag(source: source)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

/// Before there's anything to show: what's going on, in plain words.
private struct WidgetMessage: View {
    let title: String
    let message: String
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(title)
        case .accessoryRectangular, .accessoryCircular:
            VStack(alignment: .leading) {
                Text("CreatorOS").font(Theme.Font.section).widgetAccentable()
                Text(title).font(Theme.Font.caption).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(title)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .widgetAccentable()
                Text(message)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Lock Screen

/// Title, track, due: three lines.
private struct RectangularView: View {
    let snapshot: WidgetSnapshot
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if let video = snapshot.video {
                Text(video.title)
                    .font(Theme.Font.section)
                    .lineLimit(1)
                    .widgetAccentable()
                WidgetStageTrack(stage: video.stage, isAccessory: true)
                HStack(spacing: Theme.Space.xs) {
                    if WidgetDue.isOverdue(video.dueDate, now: now) {
                        Image(systemName: "exclamationmark.circle.fill").accessibilityHidden(true)
                    }
                    Text(WidgetDue.text(video.dueDate, now: now)).lineLimit(1)
                    Spacer(minLength: 0)
                    SourceTag(source: snapshot.source)
                }
                .font(Theme.Font.caption)
            } else {
                Text("Nothing in progress")
                    .font(Theme.Font.section)
                    .widgetAccentable()
                Text("Tap to add an idea")
                    .font(Theme.Font.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Readable without color

extension View {
    /// Previews only: renders as a tinted or clear Home Screen would
    /// (accented, one tone) and drops what color is left, to check every
    /// state still reads.
    @ViewBuilder
    func previewingWithoutColor(_ isOn: Bool) -> some View {
        if isOn {
            environment(\.widgetRenderingMode, .accented).grayscale(1)
        } else {
            self
        }
    }
}
