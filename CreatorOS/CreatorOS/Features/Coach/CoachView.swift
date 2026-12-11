//
//  CoachView.swift
//  CreatorOS
//
//  The native Growth Coach feed. Shown when Settings > Labs > Native Coach
//  is on; otherwise the Coach tab shows /coach.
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
                title: "Couldn't load the Coach",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
        case .loaded where model.insights.isEmpty:
            EmptyStateView(
                systemImage: "sparkles",
                title: "No insights yet",
                message: "The Coach looks for patterns in your uploads and views. Connect YouTube and keep publishing; insights appear once there's enough data to say something useful."
            )
        case .loaded:
            Text("Each insight says what kind of claim it is and how sure the Coach is.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(model.insights) { insight in
                InsightCard(insight: insight)
            }
            Text("Beta: sample insights on this device, not from your real channel yet.")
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

#Preview("Coach") {
    NavigationStack {
        CoachView()
            .navigationTitle("Coach")
            .navigationBarTitleDisplayMode(.inline)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
