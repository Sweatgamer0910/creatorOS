//
//  ChannelSection.swift
//  CreatorOS
//
//  Home's "Your Channel": subscribers and views side by side, each with a
//  sparkline of the real captures only (none with fewer than two), the
//  "as of" time, and the health score as a row with its InsightBadge.
//  Tapping opens the channel's detail; until that screen exists (prompt
//  49) it opens the Growth tab. Without a channel it's one row that
//  connects it. Then Growth's top insight, if there is one.
//

import SwiftUI

struct ChannelSection: View {
    let dashboard: DashboardSnapshot
    let health: HealthScore?
    /// Signed out: the numbers are samples, and say so.
    let isSample: Bool
    let onOpen: () -> Void

    private var history: [ChannelSnapshot] { dashboard.history }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Your Channel")
            RowGroup(rows, id: \.self) { row in
                Button(action: onOpen) {
                    HStack(spacing: Theme.Space.sm) {
                        switch row {
                        case .stats: stats
                        case .health: if let health { HealthRow(health: health) }
                        }
                        Image(systemName: "chevron.right")
                            .font(Theme.Font.caption.weight(.semibold))
                            .foregroundStyle(Theme.Palette.textMuted)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Growth")
            }
        }
    }

    private enum Row: Hashable { case stats, health }

    private var rows: [Row] { health == nil ? [.stats] : [.stats, .health] }

    private var stats: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            AdaptiveHStack(alignment: .top, spacing: Theme.Space.base) {
                ChannelStat(name: "Subscribers", values: history.map { Double($0.subscriberCount) })
                ChannelStat(name: "Views", values: history.map { Double($0.viewCount) })
            }
            if let latest = history.last {
                HStack(spacing: Theme.Space.sm) {
                    Text("As of \(latest.capturedAt.formatted(date: .abbreviated, time: .shortened))")
                    if isSample { Text("· Sample") }
                }
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// One number, its change across the captures, and its sparkline.
private struct ChannelStat: View {
    let name: String
    /// Real captured values, oldest first.
    let values: [Double]

    private var latest: Double? { values.last }
    private var change: Double? {
        guard let first = values.first, let last = values.last, values.count >= 2 else { return nil }
        return last - first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(name)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                Text(latest.map(Self.format) ?? "–")
                    .font(Theme.Font.metricSmall)
                    .foregroundStyle(Theme.Palette.text)
                    .numericChange(latest ?? 0)
                if let change {
                    Text(change.formatted(.number.sign(strategy: .always(includingZero: false)).notation(.compactName)))
                        .font(Theme.Font.caption.monospacedDigit())
                        .foregroundStyle(change > 0 ? Theme.Palette.teal : Theme.Palette.textMuted)
                        .numericChange(change)
                }
            }
            if Sparkline.isPlottable(values) {
                Sparkline(values: values, accessibilitySummary: "\(name): \(Sparkline.describe(values, noun: "captures"))")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Exact under 10,000, compact above ("47K").
    nonisolated static func format(_ value: Double) -> String {
        value < 10_000
            ? value.formatted(.number.precision(.fractionLength(0)))
            : value.formatted(.number.notation(.compactName))
    }
}

/// The rule-based health score as a row: ring, label, badge.
private struct HealthRow: View {
    let health: HealthScore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// "Insufficient Data" has no meaningful number, so the ring stays empty.
    private var hasScore: Bool { health.label != .insufficientData }

    var body: some View {
        HStack(spacing: Theme.Space.md) {
            // A plain ring: at row size the number sits in the label.
            ZStack {
                Circle()
                    .stroke(Theme.Palette.border, lineWidth: Theme.Size.scoreRingRowStroke)
                Circle()
                    .trim(from: 0, to: hasScore ? Double(health.score) / 100 : 0)
                    .stroke(health.label.tint, style: StrokeStyle(lineWidth: Theme.Size.scoreRingRowStroke, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: Theme.Size.scoreRingRow, height: Theme.Size.scoreRingRow)
            // A refreshed score fills to its new value.
            .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: health.score)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(hasScore ? "Channel Health: \(health.label.rawValue), \(health.score)" : "Channel Health: \(health.label.rawValue)")
                    .monospacedDigit()
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                InsightBadge(kind: health.type, confidence: health.confidence)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let score = hasScore ? "\(health.score) out of 100, " : ""
        return "Channel health: \(score)\(health.label.rawValue). \(health.type.label), \(health.confidence.label) confidence. \(health.summary)"
    }
}

// MARK: - No channel

/// One row in place of the channel section: connect it on the web (YouTube
/// sign-in only works in Safari).
struct ConnectChannelRow: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Your Channel")
            RowGroup([0], id: \.self) { _ in
                Button {
                    openURL(AppConfig.settingsURL)
                } label: {
                    HStack(spacing: Theme.Space.md) {
                        Image(systemName: "play.rectangle")
                            .font(Theme.Font.body)
                            .foregroundStyle(Theme.Palette.textMuted)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            Text("Connect your YouTube channel")
                                .font(Theme.Font.bodyLarge.weight(.medium))
                                .foregroundStyle(Theme.Palette.text)
                            Text("For subscribers, views and your health score. Opens Safari.")
                                .font(Theme.Font.body)
                                .foregroundStyle(Theme.Palette.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right")
                            .font(Theme.Font.caption.weight(.semibold))
                            .foregroundStyle(Theme.Palette.textMuted)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens your CreatorOS settings in Safari. Everything else works without a channel.")
            }
        }
    }
}

// MARK: - One insight

/// Growth's top insight, labeled, opening Growth.
struct TopInsight: View {
    let insight: CoachInsight
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("From Growth")
            Button(action: onOpen) {
                InsightCard(insight: insight)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Growth")
        }
    }
}

#Preview("Your channel") {
    ScrollView {
        VStack(spacing: Theme.Space.xl) {
            ChannelSection(dashboard: SampleData.dashboard, health: SampleData.healthScore, isSample: true, onOpen: {})
            ChannelSection(
                dashboard: DashboardSnapshot(channelTitle: "Sample Channel", history: Array(SampleData.dashboard.history.suffix(1))),
                health: HealthScore(
                    score: 0, label: .insufficientData,
                    summary: "Give it a couple of weeks of uploads to get a score.",
                    type: .fact, confidence: .exploratory
                ),
                isSample: false, onOpen: {}
            )
            ConnectChannelRow()
            if let insight = SampleData.insights.first {
                TopInsight(insight: insight, onOpen: {})
            }
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
