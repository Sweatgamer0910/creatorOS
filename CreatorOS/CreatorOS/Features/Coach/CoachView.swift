//
//  CoachView.swift
//  CreatorOS
//
//  The Growth tab: prioritized advice that leads somewhere. One sentence
//  from the real captures and the views chart, then Try Next (best
//  supported first), What You've Tried, the published videos, and What
//  the Numbers Say. Every insight opens InsightDetailSheet; every next
//  step does something real (a due date, an idea, a comparison). No chat.
//

import SwiftUI

struct CoachView: View {
    @Environment(\.creatorAPI) private var api
    @Environment(\.localStore) private var store
    @State private var model: CoachModel?

    var body: some View {
        Group {
            if let model {
                CoachFeed(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .task {
            // Created here because the API comes from the environment.
            if model == nil {
                model = CoachModel(api: api, progress: .log(for: store?.owner ?? .device))
            }
        }
    }
}

private struct CoachFeed: View {
    @Bindable var model: CoachModel
    @Environment(\.creatorAPI) private var api
    @Environment(\.tabContext) private var tabContext
    @Namespace private var zoom

    /// The insight whose detail is open.
    @State private var selected: CoachInsight?
    /// A step chosen in the detail, run once it has closed.
    @State private var pendingStep: GrowthStep?
    @State private var dueDateTarget: DueDateTarget?
    @State private var isAddingIdea = false
    /// A video opened outside the tab bar (previews).
    @State private var openedVideo: PublishedVideo?
    /// Channel detail opened outside the tab bar (previews).
    @State private var openedChannel: ChannelRoute?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                content
            }
            .padding(Theme.Space.base)
            .tabScrollTop()
        }
        .background(Theme.Palette.background)
        .syncRefreshable { await model.load() }
        .task { await model.loadIfNeeded() }
        .onChange(of: AuthSession.shared.profile?.youtubeConnected) {
            // Connected on the web: the Analyst's section follows.
            Task { await model.load() }
        }
        .navigationDestination(for: PublishedVideo.self) { video in
            VideoAnalysisView(video: video, all: model.videos)
                .zoomDestination(id: video, in: zoom)
        }
        .tabDestination(item: $openedVideo) { VideoAnalysisView(video: $0, all: model.videos) }
        .navigationDestination(for: ChannelRoute.self) { _ in ChannelDetailView(dashboard: model.dashboard) }
        .tabDestination(item: $openedChannel) { _ in ChannelDetailView(dashboard: model.dashboard) }
        .zoomNamespace(zoom)
        .sheet(item: $selected, onDismiss: runPendingStep) { insight in
            InsightDetailSheet(insight: insight, model: model) { pendingStep = $0 }
        }
        .sheet(isPresented: $isAddingIdea) {
            QuickIdeaSheet(onSave: { await model.saveIdea($0) }, failureMessage: takeError)
        }
        .dueDateSheet(item: $dueDateTarget)
        .alert("Couldn't do that", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            // Insights come from the channel and are never cached. The
            // outline cards carry no trend, so no chart is drawn.
            VStack(spacing: Theme.Space.base) {
                ForEach(SkeletonData.insights) { InsightCard(insight: $0) }
            }
            .skeleton(label: "Loading Growth")
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load Growth",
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
            if model.channel == .notConnected {
                ConnectChannelCard.analyst
                tried
            } else {
                advice
            }
        }
    }

    @ViewBuilder
    private var advice: some View {
        GrowthLead(dashboard: model.dashboard, isSample: isDeviceOnly(api), onOpen: openChannel)
        TryNextSection(
            advice: model.tryNext,
            hasInsights: !model.insights.isEmpty,
            hasTried: !model.progress.entries.isEmpty,
            step: { model.step(for: $0) },
            onOpen: { selected = $0 },
            onStep: run
        )
        tried
        GrowthVideosSection(videos: model.sortedVideos, message: model.videosMessage, order: $model.videoOrder) {
            Task { await model.load() }
        }
        if !model.numbersSay.isEmpty {
            NumbersSaySection(insights: model.numbersSay) { selected = $0 }
        }
        if isDeviceOnly(api) {
            Text("Sample videos and insights until you sign in, not a real channel.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
    }

    @ViewBuilder
    private var tried: some View {
        let entries = model.progress.tried
        if !entries.isEmpty {
            TriedSection(entries: entries) { selected = $0 }
        }
    }

    // MARK: Steps

    private func runPendingStep() {
        guard let step = pendingStep else { return }
        pendingStep = nil
        run(step)
    }

    private func run(_ step: GrowthStep) {
        switch step {
        case .setNextDueDate:
            Task {
                if let item = await model.nextCardToDate() {
                    dueDateTarget = DueDateTarget(item)
                } else if model.errorMessage == nil {
                    // Nothing on the Pipeline yet: that's where a video starts.
                    tabContext?.router.requestedTab = .pipeline
                }
            }
        case .startIdea:
            isAddingIdea = true
        case .compareRecentVideos:
            guard let video = model.newestVideo else { return }
            if let tabContext {
                tabContext.router.paths[tabContext.tab, default: NavigationPath()].append(video)
            } else {
                openedVideo = video
            }
        }
    }

    private func openChannel() {
        if let tabContext {
            tabContext.router.paths[tabContext.tab, default: NavigationPath()].append(ChannelRoute.detail)
        } else {
            openedChannel = .detail
        }
    }

    private func takeError() -> String? {
        defer { model.errorMessage = nil }
        return model.errorMessage
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil && selected == nil && !isAddingIdea },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

/// Growth's way into channel detail.
enum ChannelRoute: Hashable {
    case detail
}

#Preview("Growth") {
    NavigationStack {
        CoachView()
            .navigationTitle("Growth")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Growth, no channel") {
    NavigationStack {
        CoachView()
            .navigationTitle("Growth")
            .navigationBarTitleDisplayMode(.large)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero, hasChannel: false))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Growth, loading") {
    NavigationStack {
        CoachView()
            .navigationTitle("Growth")
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .seconds(60)))
    .preferredColorScheme(.dark)
}

#Preview("Growth, AX5") {
    NavigationStack {
        CoachView()
            .navigationTitle("Growth")
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.dynamicTypeSize, .accessibility5)
    .preferredColorScheme(.dark)
}
