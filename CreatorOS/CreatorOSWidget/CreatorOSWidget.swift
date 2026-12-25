//
//  CreatorOSWidget.swift
//  CreatorOSWidget
//
//  Two widgets:
//  - "Next video": Home's hero around its Stage Track, with when it's due
//    and the next step. Small and medium on the Home Screen (medium adds
//    Add Idea); rectangular and inline on the Lock Screen.
//  - "Ready to film": a circular Lock Screen gauge of videos ready to film
//    against the creator's target.
//
//  The widgets never call the API; they read the snapshot the app writes
//  to the App Group container (WidgetSnapshot.swift). Device builds have
//  no App Group until the paid developer program, so there the widgets say
//  they're not available yet (see AppGroup.swift).
//

import SwiftUI
import WidgetKit

nonisolated struct CreatorEntry: TimelineEntry {
    enum State: Hashable {
        /// This build has no App Group to read from.
        case unavailable
        /// The app hasn't written a snapshot yet.
        case waitingForApp
        case ready(WidgetSnapshot)
    }

    /// When this entry shows; "due in" is counted from here.
    let date: Date
    let state: State
    /// Previews only: show this entry as a tinted or clear Home Screen
    /// would, without color.
    var previewsWithoutColor = false
}

nonisolated struct CreatorProvider: TimelineProvider {
    func placeholder(in context: Context) -> CreatorEntry {
        CreatorEntry(date: .now, state: .ready(.sample))
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (CreatorEntry) -> Void) {
        // The gallery shows the creator's own video when there is one, and
        // the sample otherwise.
        let state = currentState()
        if context.isPreview, case .ready = state {
            completion(CreatorEntry(date: .now, state: state))
        } else if context.isPreview {
            completion(CreatorEntry(date: .now, state: .ready(.sample)))
        } else {
            completion(CreatorEntry(date: .now, state: state))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<CreatorEntry>) -> Void) {
        let state = currentState()
        // One entry now and one at each of the next seven midnights, so
        // "Due tomorrow" turns into "Due today" without waking the app. New
        // data comes from the app asking WidgetKit to reload.
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = ([Date.now] + midnights).map { CreatorEntry(date: $0, state: state) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func currentState() -> CreatorEntry.State {
        guard WidgetSnapshotStore.isAvailable else { return .unavailable }
        guard let snapshot = WidgetSnapshotStore.read() else { return .waitingForApp }
        return .ready(snapshot)
    }
}

/// The background every Home Screen widget shares. Tinted and clear styles
/// replace it with the system's own.
private struct WidgetBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Theme.Palette.surface, Theme.Palette.background],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct NextVideoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextVideoDue", provider: CreatorProvider()) { entry in
            NextVideoWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("Next video")
        .description("The video to work on next: its stage, when it's due and the next step.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct ReadyToFilmWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ReadyToFilm", provider: CreatorProvider()) { entry in
            ReadyToFilmWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetBackground() }
        }
        .configurationDisplayName("Ready to film")
        .description("How many videos are ready to film, against your target.")
        .supportedFamilies([.accessoryCircular])
    }
}

// MARK: - Samples for the gallery and previews

nonisolated extension WidgetSnapshot {
    /// The gallery's example: an obviously sample video, labeled as one.
    static var sample: WidgetSnapshot {
        WidgetSnapshot(
            video: Video(
                title: "I tried every budget mic",
                stage: .scripted,
                dueDate: Calendar.current.date(byAdding: .day, value: 2, to: .now),
                nextStep: "Plan the Shots",
                nextStepSymbol: "list.bullet.rectangle",
                roomID: "sample-room",
                ideaID: nil
            ),
            ready: Ready(count: 1, target: 3),
            source: .sample,
            updatedAt: .now
        )
    }
}

/// Every state a widget can be in, for previews.
nonisolated enum WidgetPreviewStates {
    private static func video(due days: Int?, stage: PipelineStatus = .scripted) -> WidgetSnapshot.Video {
        WidgetSnapshot.Video(
            title: "Shot on a phone: a whole week",
            stage: stage,
            dueDate: days.flatMap { Calendar.current.date(byAdding: .day, value: $0, to: .now) },
            nextStep: stage == .filming ? "Start Filming" : "Finish the Hook",
            nextStepSymbol: stage == .filming ? "video.fill" : "pencil.line",
            roomID: "r1",
            ideaID: nil
        )
    }

    private static func entry(_ video: WidgetSnapshot.Video?, ready: Int = 2, source: WidgetSnapshot.Source = .account) -> CreatorEntry {
        CreatorEntry(date: .now, state: .ready(WidgetSnapshot(
            video: video, ready: .init(count: ready, target: 3), source: source, updatedAt: .now
        )))
    }

    static let dated = entry(video(due: 1))
    static let undated = entry(video(due: nil, stage: .idea), ready: 0)
    static let overdue = entry(video(due: -2, stage: .filming), ready: 3)
    static let sample = CreatorEntry(date: .now, state: .ready(.sample))
    static let signedOut = entry(video(due: 4), ready: 1, source: .device)
    static let nothing = entry(nil, ready: 0)
    static let waiting = CreatorEntry(date: .now, state: .waitingForApp)
    static let unavailable = CreatorEntry(date: .now, state: .unavailable)

    /// The same states as a tinted or clear Home Screen shows them.
    static func withoutColor(_ entry: CreatorEntry) -> CreatorEntry {
        var entry = entry
        entry.previewsWithoutColor = true
        return entry
    }
}

#Preview("Small", as: .systemSmall) {
    NextVideoWidget()
} timeline: {
    WidgetPreviewStates.dated
    WidgetPreviewStates.undated
    WidgetPreviewStates.overdue
    WidgetPreviewStates.sample
    WidgetPreviewStates.signedOut
    WidgetPreviewStates.nothing
    WidgetPreviewStates.waiting
    WidgetPreviewStates.unavailable
}

#Preview("Medium", as: .systemMedium) {
    NextVideoWidget()
} timeline: {
    WidgetPreviewStates.dated
    WidgetPreviewStates.undated
    WidgetPreviewStates.overdue
    WidgetPreviewStates.sample
    WidgetPreviewStates.signedOut
    WidgetPreviewStates.nothing
    WidgetPreviewStates.waiting
}

#Preview("Medium, tinted or clear (no color)", as: .systemMedium) {
    NextVideoWidget()
} timeline: {
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.dated)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.undated)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.overdue)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.sample)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.signedOut)
}

#Preview("Small, tinted or clear (no color)", as: .systemSmall) {
    NextVideoWidget()
} timeline: {
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.dated)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.undated)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.overdue)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.sample)
    WidgetPreviewStates.withoutColor(WidgetPreviewStates.signedOut)
}

#Preview("Lock Screen: rectangular", as: .accessoryRectangular) {
    NextVideoWidget()
} timeline: {
    WidgetPreviewStates.dated
    WidgetPreviewStates.undated
    WidgetPreviewStates.overdue
    WidgetPreviewStates.sample
    WidgetPreviewStates.signedOut
    WidgetPreviewStates.nothing
    WidgetPreviewStates.unavailable
}

#Preview("Lock Screen: inline", as: .accessoryInline) {
    NextVideoWidget()
} timeline: {
    WidgetPreviewStates.dated
    WidgetPreviewStates.undated
    WidgetPreviewStates.overdue
    WidgetPreviewStates.sample
    WidgetPreviewStates.signedOut
    WidgetPreviewStates.nothing
}

#Preview("Lock Screen: circular", as: .accessoryCircular) {
    ReadyToFilmWidget()
} timeline: {
    WidgetPreviewStates.dated
    WidgetPreviewStates.undated
    WidgetPreviewStates.overdue
    WidgetPreviewStates.sample
    WidgetPreviewStates.signedOut
    WidgetPreviewStates.unavailable
}
