//
//  CoachView.swift
//  CreatorOS
//
//  The Analyst, in the Coach tab: each published video with YouTube's own
//  counts (tap for the comparison and lessons), then the rule-based channel
//  insights. Shown when Settings > Labs > Native Coach is on; otherwise the
//  Coach tab shows /coach.
//

import SwiftUI

struct CoachView: View {
    @Environment(\.creatorAPI) private var api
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
                model = CoachModel(api: api)
            }
        }
    }
}

private struct CoachFeed: View {
    @Bindable var model: CoachModel

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Theme.Space.base) {
                content
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .refreshable { await model.load() }
        .task { await model.loadIfNeeded() }
        .navigationDestination(for: PublishedVideo.self) { video in
            VideoAnalysisView(video: video, all: model.videos)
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
                .accessibilityLabel("Loading insights")
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load the Analyst",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
        case .loaded:
            AnalystHeader()
            PublishedVideosSection(videos: model.videos, message: model.videosMessage)
            if model.insights.isEmpty {
                EmptyStateView(
                    systemImage: "sparkles",
                    title: "No channel insights yet",
                    message: "The Analyst looks for patterns in your uploads and views. Connect YouTube and keep publishing; insights appear once there's enough data to say something useful."
                )
            } else {
                Eyebrow(text: "Across your channel")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Each insight says what kind of claim it is and how sure the Analyst is.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(model.insights) { insight in
                    InsightCard(insight: insight)
                }
            }
            Text("Beta: sample videos and insights on this device, not your real channel yet.")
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

private struct AnalystHeader: View {
    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.md) {
            TeammateGlyph(teammate: .analyst)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("The Analyst")
                    .font(Theme.Font.h2)
                    .foregroundStyle(Theme.Palette.text)
                Text("YouTube's own numbers, compared with your earlier videos using simple math. No scores. Lessons are proposals you can keep.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Published videos, newest first, each with YouTube's latest view count.
private struct PublishedVideosSection: View {
    let videos: [PublishedVideo]
    let message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Eyebrow(text: "Published videos")
            if let message {
                Text("Video numbers aren't available here yet. \(message)")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else if videos.isEmpty {
                Text("Publish a video and connect YouTube. Its views, likes and comments show here, with the date YouTube reported them.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(videos.prefix(VideoComparison.previousCount)) { video in
                        NavigationLink(value: video) { PublishedVideoRow(video: video) }
                            .buttonStyle(.plain)
                        if video.id != videos.prefix(VideoComparison.previousCount).last?.id {
                            Divider().overlay(Theme.Palette.border)
                        }
                    }
                }
                .cardSurface()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PublishedVideoRow: View {
    let video: PublishedVideo

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(video.title)
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.Space.sm)
        .frame(minHeight: Theme.Size.minTapTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the Analyst's read of this video")
    }

    private var detail: String {
        guard let latest = video.latest else { return "No captures yet" }
        let date = latest.capturedAt.formatted(date: .abbreviated, time: .omitted)
        return "\(latest.viewCount.formatted()) views as of \(date)"
    }
}

#Preview("Coach") {
    NavigationStack {
        CoachView()
            .navigationTitle("Coach")
            .navigationBarTitleDisplayMode(.inline)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}
