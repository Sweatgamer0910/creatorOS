//
//  HomeView.swift
//  CreatorOS
//
//  The native Home tab, built around one answer: what should I do next?
//  From the top: today's date (with a greeting when the account has a
//  name), the next video with its one amber step (NextStep), one-line
//  notices (sync errors, a break, the week-after question), the
//  Producer's standup, Ready to Film, the channel, and Growth's top
//  insight. Until Channel Memory has the creator's own notes, one notice
//  offers the interview. The first run's idea leads as the hero.
//  Without a YouTube channel, the channel is one row that connects it
//  and everything else works the same. With nothing in progress, the
//  hero asks what the next video is about.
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
        .homeTitle()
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

/// The camera, opened from the hero's Start Filming.
private struct FilmingTarget: Identifiable, Hashable {
    let roomID: VideoRoom.ID
    let script: Script?
    var id: VideoRoom.ID { roomID }
}

private struct HomeContent: View {
    @Bindable var model: HomeModel
    let standup: StandupModel
    @Environment(\.creatorAPI) private var api
    @Environment(\.localStore) private var store
    @Environment(\.tabContext) private var tabContext
    /// A room opened from a reminder rather than a row.
    @State private var remindedRoom: StandupDestination?
    /// A screen the hero's step opened, outside the tab bar (previews).
    @State private var opened: HomeRoute?
    @State private var filming: FilmingTarget?
    @State private var askingRetro: ProducerRetro.Video?
    @State private var editingDate: DueDateTarget?
    @AppStorage(FilmingBufferTarget.key) private var bufferTarget = Theme.Buffer.defaultTarget
    @AppStorage(FirstRun.interviewOfferedKey) private var isInterviewDeclined = false
    @State private var isShowingInterview = false
    @Namespace private var zoom
    private let reminders = Reminders.shared
    private let breakMode = BreakMode.shared

    /// Takes belong to whoever is using the app (FilmingSection does the same).
    private var takeLibrary: TakeLibrary { .library(for: store?.owner ?? .device) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                content
            }
            .padding(Theme.Space.base)
            .tabScrollTop()
        }
        .background(Theme.Palette.background)
        .zoomNamespace(zoom)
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
        .onChange(of: AuthSession.shared.profile?.youtubeConnected) {
            // YouTube was connected (or disconnected) on the web: GET /me
            // said so on the way back, so the channel section follows.
            Task { await model.load() }
        }
        .onChange(of: TeamDesk.shared.changeCount) {
            // A teammate finished or the creator decided: recount.
            Task {
                await standup.load()
                await model.load()
            }
        }
        .navigationDestination(for: StandupDestination.self) { RoomScreen(destination: $0) }
        .navigationDestination(for: HomeRoute.self) { destination(for: $0) }
        .tabDestination(item: $opened) { destination(for: $0) }
        .tabDestination(item: $remindedRoom) { RoomScreen(destination: $0) }
        .dueDateSheet(item: $editingDate) { _ in Task { await model.load() } }
        .sheet(item: $askingRetro) { video in
            ProducerRetroSheet(video: video) { answers, onSaved in
                try await model.saveRetro(video, answers: answers, onSaved: onSaved)
            }
        }
        .fullScreenCover(isPresented: $isShowingInterview) {
            MemoryInterviewView(api: api) { _ in
                // Saved answers make Channel Memory the creator's own, so
                // the row goes; nothing saved leaves it for another time.
                Task { await model.load() }
            }
        }
        .fullScreenCover(item: $filming, onDismiss: { Task { await model.load() } }) { target in
            FilmingView(roomID: target.roomID, script: target.script, library: takeLibrary)
        }
        .alert("Something went wrong", isPresented: isShowingError, presenting: model.stepError) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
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
            // The hero and Today, in outline. Home's own work comes from
            // the local store, so it's usually cached and this never shows.
            VStack(spacing: Theme.Space.xl) {
                SkeletonCard(lines: 3)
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
            hero
            notices
            TodaySection(model: standup, onShowAll: { push(.standup) })
            ReadyToFilmRow(status: model.buffer(target: bufferTarget))
            HomeChannel(model: model, isSample: isDeviceOnly(api), onOpen: { push(.channel) })
            if let insight = GrowthAdvice.top(model.insights, marked: InsightProgressLog.log(for: store?.owner ?? .device).marked) {
                TopInsight(insight: insight, onOpen: openGrowth)
            }
        }
    }

    // MARK: The hero

    @ViewBuilder
    private var hero: some View {
        if let video = model.hero {
            HomeHero(
                video: video,
                step: NextStep.step(for: video, takeCount: takeCount(for: video)),
                isWorking: model.isTakingStep,
                onStep: { take($0, on: video) },
                onEditDate: { editingDate = DueDateTarget($0) }
            )
        } else {
            QuickCaptureHero(isSaving: model.isTakingStep) { await model.saveIdea($0) }
        }
    }

    private func takeCount(for video: NextStep.Video) -> Int {
        video.room.map { takeLibrary.takes(for: $0.id).count } ?? 0
    }

    private func take(_ step: NextStep, on video: NextStep.Video) {
        Task {
            switch await model.take(step, on: video) {
            case .script(let script, let section): push(.script(script, section))
            case .room(let destination, let focus): push(.room(destination, focus))
            case .filming(let roomID, let script): filming = FilmingTarget(roomID: roomID, script: script)
            case .moved: await standup.load()
            case nil: break
            }
        }
    }

    // MARK: Notices, one line each

    @ViewBuilder
    private var notices: some View {
        let offersInterview = model.offersInterview(isDeclined: isInterviewDeclined) && !breakMode.isOnBreak
        let hasNotice = model.refreshError != nil || breakMode.until != nil
            || (model.retro != nil && !breakMode.isOnBreak) || offersInterview
        if hasNotice {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                if let refreshError = model.refreshError {
                    HomeNotice(systemImage: "exclamationmark.icloud") {
                        Text(refreshError).lineLimit(2)
                    } actions: {
                        Button("Retry") { Task { await model.load() } }
                            .buttonStyle(.creatorQuiet)
                            .fixedSize()
                    }
                }
                if let returnDay = breakMode.until {
                    BreakBanner(returnDay: returnDay) {
                        breakMode.end()
                        Task { await reminders.reschedule(using: api) }
                    }
                }
                // A question, so it waits out a break like the other nudges.
                if let retro = model.retro, !breakMode.isOnBreak {
                    ProducerRetroRow(
                        video: retro,
                        onAnswer: { askingRetro = retro },
                        onSkip: { model.skipRetro(retro) }
                    )
                }
                // The interview, offered here once rather than as a page.
                if offersInterview {
                    MemoryInterviewRow(
                        onStart: { isShowingInterview = true },
                        onDecline: { isInterviewDeclined = true }
                    )
                }
            }
        }
    }

    // MARK: Destinations

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .room(let destination, let focus):
            RoomScreen(destination: destination, focus: focus)
                .zoomDestination(id: route, in: zoom)
        case .script(let script, let section):
            ScriptEditorView(script: script, startsWriting: true, startSection: section, onSaved: { _ in
                Task { await model.load() }
            })
        case .buffer:
            BufferScreen(count: model.buffer(target:), isOnBreak: breakMode.isOnBreak)
        case .standup:
            StandupScreen(model: standup)
        case .channel:
            ChannelDetailView(dashboard: model.dashboard)
        }
    }

    /// Pushes onto the tab's path, like a NavigationLink would. Outside the
    /// tab bar (previews) there's no path, so the item push stands in.
    private func push(_ route: HomeRoute) {
        if let tabContext {
            tabContext.router.paths[tabContext.tab, default: NavigationPath()].append(route)
        } else {
            opened = route
        }
    }

    /// Growth, from its top insight.
    private func openGrowth() {
        tabContext?.router.requestedTab = .coach
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { model.stepError != nil }, set: { if !$0 { model.stepError = nil } })
    }
}

/// "Your Channel": the numbers and score, one connect row without a
/// channel, or an outline while they load (never cached, never a chart).
private struct HomeChannel: View {
    let model: HomeModel
    let isSample: Bool
    let onOpen: () -> Void

    var body: some View {
        switch model.channel {
        case .connected:
            if let dashboard = model.dashboard {
                ChannelSection(dashboard: dashboard, health: model.health, isSample: isSample, onOpen: onOpen)
            }
        case .notConnected:
            ConnectChannelRow()
        case .unknown where model.isLoadingChannel:
            SkeletonCard(lines: 2)
                .skeleton(label: "Loading your channel's numbers")
        case .unknown:
            Text("Your channel's numbers couldn't load. Pull to refresh to try again.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Title

extension View {
    /// Today's date as the large title, with a greeting above it when the
    /// account has a name (iOS 26 and later; earlier, the date alone).
    func homeTitle() -> some View {
        modifier(HomeTitle())
    }
}

private struct HomeTitle: ViewModifier {
    @Environment(\.localStore) private var store

    func body(content: Content) -> some View {
        let now = Date.now
        let greeting = HomeGreeting.line(name: store?.displayName, at: now)
        if #available(iOS 26, *) {
            content
                .navigationTitle(HomeGreeting.shortTitle(for: now))
                .toolbar {
                    ToolbarItem(placement: .largeTitle) {
                        VStack(alignment: .leading, spacing: 0) {
                            if let greeting {
                                Text(greeting)
                                    .font(Theme.Font.body.weight(.medium))
                                    .foregroundStyle(Theme.Palette.textMuted)
                            }
                            // One line when it fits: the full date, then
                            // the month shortened, then wrapped (large text).
                            ViewThatFits(in: .horizontal) {
                                dateTitle(HomeGreeting.title(for: now)).fixedSize()
                                dateTitle(HomeGreeting.mediumTitle(for: now)).fixedSize()
                                dateTitle(HomeGreeting.title(for: now))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityLabel(HomeGreeting.title(for: now))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
        } else {
            content.navigationTitle(HomeGreeting.shortTitle(for: now))
        }
    }

    private func dateTitle(_ text: String) -> some View {
        Text(text)
            .font(Theme.Font.display)
            .foregroundStyle(Theme.Palette.text)
    }
}

#Preview("Home") {
    NavigationStack {
        HomeView()
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Home, no channel") {
    NavigationStack {
        HomeView()
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero, hasChannel: false))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Home, nothing made yet") {
    NavigationStack {
        HomeView()
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero, ideas: [], hasChannel: false, scripts: [], pipeline: [], rooms: []))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Home, loading") {
    NavigationStack {
        HomeView()
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .seconds(60)))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Home, AX5") {
    NavigationStack {
        HomeView()
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .environment(\.dynamicTypeSize, .accessibility5)
    .preferredColorScheme(.dark)
}
