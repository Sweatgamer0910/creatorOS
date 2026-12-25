//
//  SeriesView.swift
//  CreatorOS
//
//  One series: how far it's got ("4 of 10 published"), then its episodes
//  in order, each with its Stage Track. Tapping an episode opens its
//  Video Room.
//

import SwiftUI

struct SeriesView: View {
    let series: Series
    let model: IdeaLabModel

    @State private var researching: Idea?
    @Namespace private var zoom

    private var board: IdeaBoard { model.board }

    var body: some View {
        let episodes = board.episodes(of: series.id)
        let progress = board.progress(of: series.id)
        List {
            Section {
                SeriesSummary(series: series, progress: progress)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: Theme.Space.base, bottom: Theme.Space.sm, trailing: Theme.Space.base))
            }
            if episodes.isEmpty {
                EmptyStateView(
                    systemImage: "square.stack",
                    title: "No episodes yet",
                    message: "Long-press an idea in Ideas and choose Move to Series to make it the next episode."
                )
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(episodes) { item in
                        Button { researching = item.idea } label: {
                            IdeaRow(item: item, showsSeries: false, alwaysShowsTrack: true)
                        }
                        .buttonStyle(.plain)
                        .zoomSource(id: item.id, in: zoom)
                        .studioListRow()
                    }
                } header: {
                    SectionHeader("Episodes")
                        .textCase(nil)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
        .navigationTitle(series.title)
        .navigationBarTitleDisplayMode(.inline)
        .tabDestination(item: $researching) { idea in
            RoomResearchView(idea: idea)
                .zoomDestination(id: idea.id, in: zoom)
        }
    }
}

/// The description and cadence, if any, and progress in words with a bar.
private struct SeriesSummary: View {
    let series: Series
    let progress: IdeaBoard.SeriesProgress

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(progress.label)
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.text)
                .contentTransition(.numericText(value: Double(progress.published)))
            if progress.total > 0 {
                ProgressView(value: Double(progress.published), total: Double(progress.total))
                    .tint(Theme.Palette.teal)
                    .accessibilityHidden(true)
            }
            if let description = series.description, !description.isEmpty {
                Text(description)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let cadence = series.cadence, !cadence.isEmpty {
                Label(cadence, systemImage: "calendar")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Series") {
    @Previewable @State var model = IdeaLabModel(api: MockCreatorAPI(latency: .zero))
    NavigationStack {
        SeriesView(series: SampleData.series[0], model: model)
    }
    .task { await model.load() }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}
