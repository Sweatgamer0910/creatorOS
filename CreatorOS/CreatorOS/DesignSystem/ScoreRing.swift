//
//  ScoreRing.swift
//  CreatorOS
//
//  The health score ring and the score label colors.
//  Shared with the widget extension.
//

import SwiftUI

/// A progress ring with the score in the middle.
struct ScoreRing: View {
    /// nil draws an empty ring with a dash.
    let score: Int?
    let tint: Color
    var diameter: CGFloat = Theme.Size.scoreRing
    var lineWidth: CGFloat = Theme.Size.scoreRingStroke
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.Palette.border, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: Double(score ?? 0) / 100)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(score.map(String.init) ?? "–")
                .font(Theme.Font.metric)
                // Rolls to a new score when the caller animates the change
                // (Home does); a cross-fade under Reduce Motion.
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(score ?? 0)))
                .foregroundStyle(Theme.Palette.text)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(lineWidth)
        }
        .frame(width: diameter, height: diameter)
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
