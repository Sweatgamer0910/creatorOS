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
    /// A video changed stage (after the move saved), or a chart scrubbed to a new point.
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Something saved, accepted or done, once it really is.
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    /// Something failed and needs attention.
    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    /// A card lifted for dragging (`.light`). Nothing else uses it.
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
