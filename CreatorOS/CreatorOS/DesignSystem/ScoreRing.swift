//
//  ScoreRing.swift
//  CreatorOS
//
//  The health score label colors. (The file keeps its name so the widget
//  target's membership doesn't change.)
//  Shared with the widget extension.
//

import SwiftUI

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
