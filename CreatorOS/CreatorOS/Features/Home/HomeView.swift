//
//  HomeView.swift
//  CreatorOS
//
//  The native Home tab: a quiet banner while on a break, the Producer's
//  standup and week-after questions, the videos ready to film against the
//  creator's target, then the health score, what's next, and the channel
//  at a glance. Without a YouTube channel, the channel parts say how to
//  connect and everything else works the same.
//

import SwiftUI

struct HomeView: View {
    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @State private var model: HomeModel?
    @State private var standup: StandupModel?

    var body: some View {
        Group {
            if let model, let standup {
                HomeContent(model: model, standup: standup)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            // Created here because the API comes from the environment.
            if model == nil {
                model = HomeModel(api: api)
            }
            if standup == nil {
                standup = StandupModel(api: api, engine: engine)
            }
        }
    }
}

private struct HomeContent: View {
    @Bindable var model: HomeModel
    let standup: StandupModel
    @Environment(\.creatorAPI) private var api
    /// A room opened from a reminder rather than a standup row.
    @State private var remindedRoom: StandupDestination?
    @State private var askingRetro: ProducerRetro.Video?
    @State private var editingDate: DueDateTarget?
    @AppStorage(FilmingBufferTarget.key) private var bufferTarget = Theme.Buffer.defaultTarget
    private let reminders = Reminders.shared
    private let breakMode = BreakMode.shared

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.base) {
                content
            }
            .padding(Theme.Space.base)
            .tabScrollTop()
        }
        .background(Theme.Palette.background)
        .syncRefreshable {
            async let home: Void = model.load()
            async let team: Void = standup.load()
            _ = await (home, team)
        }
        .task { await model.loadIfNeeded() }
        .task { await standup.load() }
        .onChange(of: breakMode.until) {
            // A break started or ended: the standup holds or shows nudges.
            Task { await standup.load() }
        }
        .onChange(of: TeamDesk.shared.changeCount) {
            // A teammate finished or the creator decided: recount.
            Task { await standup.load() }
        }
        .navigationDestination(for: StandupDestination.self) { RoomScreen(destination: $0) }
        .tabDestination(item: $remindedRoom) { RoomScreen(destination: $0) }
        .dueDateSheet(item: $editingDate) { _ in Task { await model.load() } }
        .sheet(item: $askingRetro) { video in
            ProducerRetroSheet(video: video) { answers, onSaved in
                try await model.saveRetro(video, answers: answers, onSaved: onSaved)
            }
        }
        .onChange(of: reminders.requestedRoom, initial: true) { _, room in
            // A due-date reminder was tapped: open its room.
            guard let room else { return }
            remindedRoom = room
            reminders.requestedRoom = nil
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            // The standup, Ready to Film and Next Up, in outline. Home's
            // own work comes from the local store, so it's usually cached.
            VStack(spacing: Theme.Space.base) {
                SkeletonCard(lines: 5)
                SkeletonCard(lines: 2)
                SkeletonCard(lines: 2)
            }
            .skeleton(cachedIn: .contentItem)
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load Home",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
        case .loaded:
            if let refreshError = model.refreshError {
                InlineErrorBanner(message: refreshError) {
                    Task { await model.load() }
                }
            }
            if let returnDay = breakMode.until {
                BreakBanner(returnDay: returnDay) {
                    breakMode.end()
                    Task { await reminders.reschedule(using: api) }
                }
            }
            StandupCard(model: standup)
            // A question, so it waits out a break like the other nudges.
            if let retro = model.retro, !breakMode.isOnBreak {
                ProducerRetroCard(
                    video: retro,
                    onAnswer: { askingRetro = retro },
                    onSkip: { model.skipRetro(retro) }
                )
            }
            ReadyToFilmCard(
                status: model.buffer(target: bufferTarget),
                target: $bufferTarget,
                isOnBreak: breakMode.isOnBreak
            )
            if model.channel == .connected, let health = model.health {
                HealthScoreCard(health: health)
            }
            NextUpCard(item: model.nextUp, undated: model.undated) { editingDate = DueDateTarget($0) }
            switch model.channel {
            case .connected:
                if let dashboard = model.dashboard {
                    ChannelStatsCard(dashboard: dashboard)
                }
            case .notConnected:
                ConnectChannelCard.home
            case .unknown where model.isLoadingChannel:
                // Channel numbers are never cached. No chart in the
                // outline: a placeholder trend could be read as real.
                SkeletonCard(lines: 3)
                    .skeleton(label: "Loading your channel's numbers")
            case .unknown:
                Text("Your channel's numbers couldn't load. Pull to refresh to try again.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if isDeviceOnly(api) {
                Text("Channel numbers are samples until you sign in. What you make is kept on this iPhone.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

}

#Preview("Home") {
    NavigationStack {
        HomeView()
            .navigationTitle("Home")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Home, no channel") {
    NavigationStack {
        HomeView()
            .navigationTitle("Home")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero, hasChannel: false))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}
