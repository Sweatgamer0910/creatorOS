//
//  HealthScoreCard.swift
//  CreatorOS
//
//  The rule-based Channel Health Score as a ring, always shown with its
//  InsightBadge so it never looks more certain than it is.
//

import SwiftUI

struct HealthScoreCard: View {
    let health: HealthScore

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// "Insufficient Data" has no meaningful number, so the ring stays empty.
    private var hasScore: Bool { health.label != .insufficientData }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Channel Health")

            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.base))
                : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Space.base))
            layout {
                ScoreRing(score: hasScore ? health.score : nil, tint: health.label.tint)
                    // A refreshed score rolls to its new value.
                    .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: health.score)
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text(health.label.rawValue)
                        .font(Theme.Font.h2)
                        .foregroundStyle(health.label.tint)
                    InsightBadge(kind: health.type, confidence: health.confidence)
                }
            }

            Text(health.summary)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let score = hasScore ? "\(health.score) out of 100, " : ""
        return "Channel health: \(score)\(health.label.rawValue). \(health.type.label), \(health.confidence.label) confidence. \(health.summary)"
    }
}

#Preview("Health score") {
    VStack(spacing: Theme.Space.base) {
        HealthScoreCard(health: SampleData.healthScore)
        HealthScoreCard(health: HealthScore(
            score: 0,
            label: .insufficientData,
            summary: "Connect YouTube and give it a couple of weeks of uploads to get a score.",
            type: .fact,
            confidence: .exploratory
        ))
    }
    .padding(Theme.Space.base)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
