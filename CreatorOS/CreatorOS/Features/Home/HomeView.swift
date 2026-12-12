//
//  HomeView.swift
//  CreatorOS
//
//  The native Home tab: the Producer's standup first, then the health
//  score, what's next, and the channel at a glance. Shown when Settings > Labs > Native Home is on; otherwise the
//  tab shows /dashboard.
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
    /// A room opened from a reminder rather than a standup row.
    @State private var remindedRoom: StandupDestination?
    private let reminders = Reminders.shared

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Space.base) {
                content
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .refreshable {
            async let home: Void = model.load()
            async let team: Void = standup.load()
            _ = await (home, team)
        }
        .task { await model.loadIfNeeded() }
        .task { await standup.load() }
        .onChange(of: TeamDesk.shared.changeCount) {
            // A teammate finished or the creator decided: recount.
            Task { await standup.load() }
        }
        .navigationDestination(for: StandupDestination.self) { RoomScreen(destination: $0) }
        .navigationDestination(item: $remindedRoom) { RoomScreen(destination: $0) }
        .onChange(of: reminders.requestedRoom, initial: true) { _, room in
            // A due-date reminder was tapped: open its room.
            guard let room else { return }
            remindedRoom = room
            reminders.requestedRoom = nil
        }
        .alert("Couldn't refresh", isPresented: isShowingError, presenting: model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: Theme.Size.readableText)
                .accessibilityLabel("Loading your channel")
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load Home",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
        case .loaded:
            StandupCard(model: standup)
            if let health = model.health {
                HealthScoreCard(health: health)
            }
            NextUpCard(item: model.nextUp)
            if let dashboard = model.dashboard {
                if dashboard.channelTitle == nil {
                    ConnectChannelCard()
                } else {
                    ChannelStatsCard(dashboard: dashboard)
                }
            }
            Text("Beta: sample data on this device only, not your real channel yet.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

/// The room a standup row or reminder points at.
private struct RoomScreen: View {
    let destination: StandupDestination

    var body: some View {
        switch destination {
        case .room(let id, let title): RoomResearchView(roomID: id, title: title)
        case .idea(let idea): RoomResearchView(idea: idea)
        }
    }
}

/// Shown instead of stats until a YouTube channel is connected.
private struct ConnectChannelCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Eyebrow(text: "Your channel")
            Text("Connect YouTube to see your stats")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
            Text("Open Settings › Profile and account and connect your channel. Subscribers, views and trends appear here after the first capture.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

#Preview("Home") {
    NavigationStack {
        HomeView()
            .navigationTitle("Home")
            .navigationBarTitleDisplayMode(.inline)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}
