//
//  Haptics.swift
//  CreatorOS
//
//  One place for haptic feedback so it stays consistent and sparing.
//  Prefer SwiftUI's `.sensoryFeedback(_:trigger:)` on views; use this only
//  from non-view code (view models, the web bridge).
//

import UIKit

@MainActor
enum Haptics {
    /// A card moved to a new pipeline stage, a toggle flipped.
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Something saved or completed (idea created, script section marked done).
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    /// Something failed and needs attention.
    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    /// Drag pick-up / drop.
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
