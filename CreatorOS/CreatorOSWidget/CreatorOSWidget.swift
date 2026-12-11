//
//  CreatorOSWidget.swift
//  CreatorOSWidget
//
//  "Next video due" for the home screen. Small: title, stage and days
//  left. Medium: the same plus the channel health score.
//
//  The widget never calls the API; it reads the snapshot the app writes
//  to the App Group container (WidgetSnapshot.swift). Device builds have
//  no App Group until the paid developer program, so there the widget
//  says it's not available yet (see AppGroup.swift).
//

import SwiftUI
import WidgetKit

nonisolated struct NextVideoEntry: TimelineEntry {
    enum State: Hashable {
        /// This build has no App Group to read from.
        case unavailable
        /// The app hasn't written a snapshot yet.
        case waitingForApp
        case ready(WidgetSnapshot)
    }

    /// When this entry shows; "days left" is counted from here.
    let date: Date
    let state: State
}

nonisolated struct NextVideoProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextVideoEntry {
        NextVideoEntry(date: .now, state: .ready(.sample))
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (NextVideoEntry) -> Void) {
        // The widget gallery shows sample content until there's real data.
        let state = currentState()
        if context.isPreview, case .ready = state {
            completion(NextVideoEntry(date: .now, state: state))
        } else if context.isPreview {
            completion(NextVideoEntry(date: .now, state: .ready(.sample)))
        } else {
            completion(NextVideoEntry(date: .now, state: state))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<NextVideoEntry>) -> Void) {
        let state = currentState()
        // One entry now and one at each of the next seven midnights, so
        // "days left" stays right without waking the app. New data comes
        // from the app asking WidgetKit to reload.
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = ([Date.now] + midnights).map { NextVideoEntry(date: $0, state: state) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func currentState() -> NextVideoEntry.State {
        guard WidgetSnapshotStore.isAvailable else { return .unavailable }
        guard let snapshot = WidgetSnapshotStore.read() else { return .waitingForApp }
        return .ready(snapshot)
    }
}

struct CreatorOSWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextVideoDue", provider: NextVideoProvider()) { entry in
            NextVideoWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(
                        colors: [Theme.Palette.surface, Theme.Palette.background],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
        }
        .configurationDisplayName("Next video due")
        .description("Your next video due. The medium size adds your channel health score.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

nonisolated extension WidgetSnapshot {
    /// Gallery and preview content, built from SampleData.
    static var sample: WidgetSnapshot {
        WidgetSnapshot(
            nextVideo: nextVideo(in: SampleData.pipeline),
            health: SampleData.healthScore,
            isSampleData: true,
            updatedAt: .now
        )
    }
}
