//
//  InsightCard.swift
//  CreatorOS
//
//  One Growth Coach insight. The InsightBadge always comes first: what kind
//  of claim this is (Fact, Pattern, Recommendation, Hypothesis) and how
//  sure the coach is. The sparkline appears only for real trendData.
//

import SwiftUI

struct InsightCard: View {
    let insight: CoachInsight

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            InsightBadge(kind: insight.type, confidence: insight.confidence)

            Text(insight.message)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)

            if let evidence = insight.evidence, !evidence.isEmpty {
                Label {
                    Text(evidence)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "chart.bar.doc.horizontal")
                        .accessibilityHidden(true)
                }
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityLabel("Evidence: \(evidence)")
            }

            if let trend = insight.trendData, Sparkline.isPlottable(trend) {
                Sparkline(values: trend, accessibilitySummary: "Trend: \(Sparkline.describe(trend, noun: "days"))")
            }
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

#Preview("Insight kinds") {
    ScrollView {
        VStack(spacing: Theme.Space.base) {
            ForEach(SampleData.insights) { insight in
                InsightCard(insight: insight)
            }
            InsightCard(insight: CoachInsight(
                id: "hyp",
                type: .hypothesis,
                confidence: .exploratory,
                message: "Shorter titles might lift click-through on your tutorials.",
                evidence: "Based on 3 videos, too few to be sure."
            ))
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
