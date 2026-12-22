//
//  WidgetSync.swift
//  CreatorOS
//
//  Keeps the home screen widget's snapshot current. Called when the app
//  becomes active and whenever Home refreshes. Only asks WidgetKit to
//  reload when something the widget shows has changed, to stay within the
//  system's reload budget.
//

import Foundation
import WidgetKit

@MainActor
enum WidgetSync {

    /// Fetches what the widget needs and writes it.
    static func refresh(using api: any CreatorAPI) async {
        guard WidgetSnapshotStore.isAvailable else { return }
        async let pipeline = try? api.listPipeline()
        async let latestHealth = try? api.healthScore()
        let (items, score) = await (pipeline, latestHealth)
        // Offline or failing: keep the last good snapshot rather than
        // blanking the widget.
        guard items != nil || score != nil else { return }
        // Offline (a due date changed with no signal), the score can't be
        // fetched: keep the last one rather than blanking it.
        let health = score ?? WidgetSnapshotStore.read()?.health
        update(pipeline: items ?? [], health: health, isSampleData: isDeviceOnly(api))
    }

    /// Writes from data the caller already has (Home's refresh).
    static func update(pipeline: [ContentItem], health: HealthScore?, isSampleData: Bool) {
        guard WidgetSnapshotStore.isAvailable else { return }
        let snapshot = WidgetSnapshot(
            nextVideo: WidgetSnapshot.nextVideo(in: pipeline),
            health: health,
            isSampleData: isSampleData,
            updatedAt: .now
        )
        if let current = WidgetSnapshotStore.read(), current.hasSameContent(as: snapshot) {
            return
        }
        do {
            try WidgetSnapshotStore.write(snapshot)
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            // The widget keeps its last snapshot; nothing for the user to do.
        }
    }
}
