//
//  ChannelDetailView.swift
//  CreatorOS
//
//  The channel's numbers in full (DESIGN.md rule 6): pick a metric and a
//  range, read the value and its date, then the sentence code wrote, then
//  the chart of real captures. Scrub to read any capture; publish days sit
//  on the time axis. A table of the same captures is behind the toolbar
//  button. Opened from Home's "Your Channel" and Growth's chart.
//

import Charts
import SwiftUI

struct ChannelDetailView: View {
    /// What the opening screen already had, shown at once while it refreshes.
    let dashboard: DashboardSnapshot?

    @Environment(\.creatorAPI) private var api
    @State private var model: ChannelDetailModel?

    var body: some View {
        Group {
            if let model {
                ChannelDetailContent(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .navigationTitle("Your Channel")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if model == nil {
                model = ChannelDetailModel(api: api, dashboard: dashboard)
            }
        }
    }
}

private struct ChannelDetailContent: View {
    @Bindable var model: ChannelDetailModel
    @Environment(\.creatorAPI) private var api

    @State private var showsTable = false
    /// The capture being scrubbed; nil shows the latest.
    @State private var scrubbed: ChannelSeries.Point?
    @State private var openedVideo: PublishedVideo?
    @AppStorage(FeatureFlags.askAboutThisKey) private var asksAboutThis = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                content
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .refreshable { await model.load() }
        .task { await model.load() }
        .toolbar {
            if model.history.count >= 2 {
                ToolbarItem(placement: .primaryAction) {
                    Button(showsTable ? "Show Chart" : "Show Table", systemImage: showsTable ? "chart.xyaxis.line" : "tablecells") {
                        showsTable.toggle()
                    }
                }
            }
        }
        .tabDestination(item: $openedVideo) { VideoAnalysisView(video: $0, all: model.videos) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            SkeletonCard(lines: 4)
                .skeleton(label: "Loading your channel's numbers")
        case .failed(let message):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn't load your channel",
                message: message,
                actionTitle: "Try Again",
                action: { Task { await model.load() } }
            )
        case .loaded:
            if let latest = model.latest {
                pickers
                if model.history.count < 2 {
                    SingleCapture(snapshot: latest, metric: model.metric, isSample: isDeviceOnly(api))
                } else if showsTable {
                    CaptureTable(points: model.points, metric: model.metric)
                } else {
                    chartSection
                }
                // Labs, off by default.
                if asksAboutThis {
                    AskSection(
                        subject: .channel(history: model.history, videos: model.videos),
                        isSampleData: isDeviceOnly(api),
                        onOpenVideo: { id in openedVideo = model.videos.first { $0.id == id } }
                    )
                    .padding(.top, Theme.Space.lg)
                }
            } else {
                EmptyStateView(
                    systemImage: "chart.xyaxis.line",
                    title: "No numbers yet",
                    message: "YouTube hasn't reported your channel yet. The first numbers usually arrive within a day of connecting."
                )
            }
        }
    }

    private var pickers: some View {
        VStack(spacing: Theme.Space.sm) {
            Picker("Metric", selection: $model.metric) {
                ForEach(ChannelSeries.Metric.allCases) { Text($0.label).tag($0) }
            }
            if model.ranges.count > 1 {
                Picker("Range", selection: $model.range) {
                    ForEach(model.ranges) { Text($0.label).tag($0) }
                }
            }
        }
        .pickerStyle(.segmented)
        .onChange(of: model.metric) { Haptics.selection() }
        .onChange(of: model.range) { Haptics.selection() }
    }

    @ViewBuilder
    private var chartSection: some View {
        let points = model.points
        if let latest = points.last {
            ChannelHeader(
                point: scrubbed ?? latest, metric: model.metric,
                isLatest: scrubbed == nil, isSample: isDeviceOnly(api)
            )
            if let sentence = ChannelSeries.sentence(points, metric: model.metric) {
                Text(sentence)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let window = model.window {
                ChannelChart(
                    points: points, metric: model.metric, window: window,
                    publishDays: model.publishDays, scrubbed: $scrubbed,
                    onOpenVideo: { openedVideo = $0 }
                )
            }
        }
    }
}

// MARK: - Header

/// The value in large type and the date it was captured.
private struct ChannelHeader: View {
    let point: ChannelSeries.Point
    let metric: ChannelSeries.Metric
    let isLatest: Bool
    let isSample: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(point.value.formatted())
                .font(Theme.Font.display.monospacedDigit())
                .foregroundStyle(Theme.Palette.text)
                .numericChange(Double(point.value))
            Text(dateLine)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(metric.label): \(point.value.formatted()). \(dateLine)")
    }

    private var dateLine: String {
        let date = point.date.formatted(date: .abbreviated, time: .shortened)
        let line = isLatest ? "\(metric.label) as of \(date)" : "\(metric.label) on \(date)"
        return isSample ? "\(line) · Sample" : line
    }
}

// MARK: - One capture

/// With a single capture there's no trend, so no chart: the number, when
/// it was reported, and when a trend will appear.
private struct SingleCapture: View {
    let snapshot: ChannelSnapshot
    let metric: ChannelSeries.Metric
    let isSample: Bool

    var body: some View {
        ChannelHeader(
            point: ChannelSeries.Point(date: snapshot.capturedAt, value: metric.value(of: snapshot), segment: 0),
            metric: metric, isLatest: true, isSample: isSample
        )
        Text("YouTube has reported your channel once so far. The trend appears after its second report, usually the next day.")
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Table

/// The same captures as rows, newest first, each with its change from the
/// capture before.
private struct CaptureTable: View {
    let points: [ChannelSeries.Point]
    let metric: ChannelSeries.Metric

    private struct Row: Identifiable {
        var id: Date { point.date }
        let point: ChannelSeries.Point
        let change: Int?
    }

    private var rows: [Row] {
        points.indices.reversed().map { index in
            Row(point: points[index], change: index > 0 ? points[index].value - points[index - 1].value : nil)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("\(metric.label), Each Capture")
            RowGroup(rows) { row in
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                    Text(row.point.date.formatted(date: .abbreviated, time: .shortened))
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.textMuted)
                    Spacer(minLength: Theme.Space.sm)
                    Text(row.point.value.formatted())
                        .font(Theme.Font.bodyLarge.monospacedDigit())
                        .foregroundStyle(Theme.Palette.text)
                    if let change = row.change {
                        Text(change.formatted(.number.sign(strategy: .always(includingZero: false))))
                            .font(Theme.Font.caption.monospacedDigit())
                            .foregroundStyle(change > 0 ? Theme.Palette.teal : Theme.Palette.textMuted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text("Captured from YouTube once a day. Kept for 30 days, as YouTube's policy requires.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Previews

#Preview("Channel detail") {
    NavigationStack {
        ChannelDetailView(dashboard: SampleData.dashboard)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Channel detail, 30 days with gaps") {
    NavigationStack {
        ChannelDetailView(dashboard: ChannelDetailPreviewData.month)
    }
    .environment(\.creatorAPI, ChannelDetailPreviewData.api)
    .preferredColorScheme(.dark)
}

#Preview("Channel detail, one capture") {
    NavigationStack {
        ChannelDetailView(dashboard: DashboardSnapshot(channelTitle: "Sample", history: Array(SampleData.dashboard.history.suffix(1))))
    }
    .environment(\.creatorAPI, ChannelDetailPreviewData.single)
    .preferredColorScheme(.dark)
}

#Preview("Channel detail, AX5") {
    NavigationStack {
        ChannelDetailView(dashboard: SampleData.dashboard)
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.dynamicTypeSize, .accessibility5)
    .preferredColorScheme(.dark)
}
