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

    /// "Insufficient Data" has no meaningful number, so the ring stays empty.
    private var hasScore: Bool { health.label != .insufficientData }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Eyebrow(text: "Channel health")

            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.base))
                : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Space.base))
            layout {
                ScoreRing(score: hasScore ? health.score : nil, tint: health.label.tint)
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

/// A progress ring with the score in the middle.
struct ScoreRing: View {
    /// nil draws an empty ring with a dash.
    let score: Int?
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.Palette.border, lineWidth: Theme.Size.scoreRingStroke)
            Circle()
                .trim(from: 0, to: Double(score ?? 0) / 100)
                .stroke(tint, style: StrokeStyle(lineWidth: Theme.Size.scoreRingStroke, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(score.map(String.init) ?? "–")
                .font(Theme.Font.metric)
                .foregroundStyle(Theme.Palette.text)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(Theme.Size.scoreRingStroke)
        }
        .frame(width: Theme.Size.scoreRing, height: Theme.Size.scoreRing)
        .accessibilityHidden(true)
    }
}

extension HealthScore.Label {
    /// Teal for healthy, amber to flag, red for risk, quiet when unknown.
    var tint: Color {
        switch self {
        case .excellent, .good: Theme.Palette.teal
        case .needsAttention: Theme.Palette.accent
        case .atRisk: Theme.Palette.danger
        case .insufficientData: Theme.Palette.textMuted
        }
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
