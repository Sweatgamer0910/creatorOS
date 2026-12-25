//
//  WidgetSync.swift
//  CreatorOS
//
//  Keeps the widgets' snapshot current. Called when the app becomes
//  active, after a due date changes, and whenever Home refreshes. The
//  widgets show what Home shows: the same hero (FirstRun.hero), the same
//  next step (NextStep) and the same ready-to-film count (FilmingBuffer).
//  Only asks WidgetKit to reload when something shown has changed, to stay
//  within the system's reload budget.
//

import Foundation
import WidgetKit

@MainActor
enum WidgetSync {

    /// Fetches what the widgets need and writes it.
    static func refresh(using api: any CreatorAPI) async {
        guard WidgetSnapshotStore.isAvailable else { return }
        async let pipeline = try? api.listPipeline()
        async let rooms = try? api.listRooms()
        async let scripts = try? api.listScripts()
        async let ideas = try? api.listIdeas()
        let (items, loadedRooms, loadedScripts, loadedIdeas) = await (pipeline, rooms, scripts, ideas)
        // Offline or failing: keep the last good snapshot rather than
        // blanking the widget.
        guard let items else { return }
        update(
            pipeline: items, rooms: loadedRooms ?? [], scripts: loadedScripts ?? [], ideas: loadedIdeas ?? [],
            source: isDeviceOnly(api) ? .device : .account
        )
    }

    /// Writes from data the caller already has (Home's refresh).
    static func update(
        pipeline: [ContentItem], rooms: [VideoRoom], scripts: [Script], ideas: [Idea],
        source: WidgetSnapshot.Source
    ) {
        guard WidgetSnapshotStore.isAvailable else { return }
        let library = TakeLibrary.library(for: source == .account ? .account : .device)
        let snapshot = snapshot(
            pipeline: pipeline, rooms: rooms, scripts: scripts, ideas: ideas,
            pin: FirstRun.PinStore().pin,
            target: UserDefaults.standard.object(forKey: FilmingBufferTarget.key) as? Int ?? Theme.Buffer.defaultTarget,
            takeCount: { library.takes(for: $0).count },
            source: source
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

    /// What the widgets show, worked out the way Home works it out.
    nonisolated static func snapshot(
        pipeline: [ContentItem], rooms: [VideoRoom], scripts: [Script], ideas: [Idea],
        pin: FirstRun.HeroPin?, target: Int, takeCount: (VideoRoom.ID) -> Int,
        source: WidgetSnapshot.Source, now: Date = .now
    ) -> WidgetSnapshot {
        let videos = NextStep.videos(pipeline: pipeline, rooms: rooms, scripts: scripts, ideas: ideas)
        let hero = FirstRun.hero(in: videos, pin: pin, now: now)
        let video = hero.map { hero in
            let step = NextStep.step(for: hero, takeCount: hero.room.map { takeCount($0.id) } ?? 0)
            return WidgetSnapshot.Video(
                title: hero.title,
                stage: hero.stage,
                dueDate: hero.dueDate,
                nextStep: step?.title,
                nextStepSymbol: step?.systemImage,
                roomID: hero.room?.id,
                ideaID: hero.ideaID
            )
        }
        let buffer = FilmingBuffer.status(rooms: rooms, scripts: scripts, target: target)
        return WidgetSnapshot(
            video: video,
            ready: WidgetSnapshot.Ready(count: buffer.readyCount, target: buffer.target),
            source: source,
            updatedAt: now
        )
    }
}
