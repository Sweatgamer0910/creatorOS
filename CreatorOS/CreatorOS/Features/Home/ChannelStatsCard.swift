//
//  ChannelStatsCard.swift
//  CreatorOS
//
//  Subscribers, views and videos from the captured channel snapshots. Each
//  sparkline plots only those real captures; with fewer than two there's
//  no trend to draw, and the card says so instead.
//

import SwiftUI

struct ChannelStatsCard: View {
    let dashboard: DashboardSnapshot

    private var history: [ChannelSnapshot] { dashboard.history }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.base) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                SectionHeader(dashboard.channelTitle ?? "Your Channel")
                if let first = history.first, history.count >= 2 {
                    Text("\(history.count) captures since \(first.capturedAt.formatted(.dateTime.month(.abbreviated).day()))")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                } else if let only = history.first {
                    // One capture: the numbers are real, but there's no
                    // trend yet, so say when YouTube reported them.
                    Text("As of \(only.capturedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            }

            StatRow(name: "Subscribers", values: history.map { Double($0.subscriberCount) })
            Divider().overlay(Theme.Palette.border)
            StatRow(name: "Views", values: history.map { Double($0.viewCount) })
            Divider().overlay(Theme.Palette.border)
            StatRow(name: "Videos", values: history.map { Double($0.videoCount) })

            if history.count < 2 {
                Text("Trends appear once CreatorOS has captured your channel on at least two days.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .cardSurface()
    }
}

/// One stat: latest value, change across the captures, and its sparkline.
private struct StatRow: View {
    let name: String
    /// Real captured values, oldest first.
    let values: [Double]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var latest: Double? { values.last }
    private var change: Double? {
        guard let first = values.first, let last = values.last, values.count >= 2 else { return nil }
        return last - first
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Space.base))
        layout {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(name)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                Text(latest.map(Self.format) ?? "–")
                    .font(Theme.Font.metricSmall)
                    .foregroundStyle(Theme.Palette.text)
                    .numericChange(latest ?? 0)
                if let change {
                    Text(change.formatted(.number.sign(strategy: .always(includingZero: false)).notation(.compactName)))
                        .font(Theme.Font.mono)
                        .foregroundStyle(change > 0 ? Theme.Palette.teal : Theme.Palette.textMuted)
                        .numericChange(change)
                }
            }
            // Numbers and chart split the row evenly, so all three charts
            // line up whatever the width of the number.
            .frame(maxWidth: .infinity, alignment: .leading)

            if Sparkline.isPlottable(values) {
                Sparkline(values: values, accessibilitySummary: "\(name): \(Sparkline.describe(values, noun: "captures"))")
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Exact under 10,000, compact above ("47K").
    nonisolated static func format(_ value: Double) -> String {
        value < 10_000
            ? value.formatted(.number.precision(.fractionLength(0)))
            : value.formatted(.number.notation(.compactName))
    }
}

#Preview("Stats") {
    VStack(spacing: Theme.Space.base) {
        ChannelStatsCard(dashboard: SampleData.dashboard)
        ChannelStatsCard(dashboard: DashboardSnapshot(
            channelTitle: "Sample Channel",
            history: Array(SampleData.dashboard.history.suffix(1))
        ))
    }
    .padding(Theme.Space.base)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
