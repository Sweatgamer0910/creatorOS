//
//  StageChip.swift
//  CreatorOS
//
//  A pipeline stage as a small capsule.
//  Shared with the widget extension.
//

import SwiftUI

/// The pipeline stage as a small capsule.
struct StageChip: View {
    let status: PipelineStatus

    var body: some View {
        Text(status.label.uppercased())
            .font(Theme.Font.eyebrow)
            .tracking(1)
            .foregroundStyle(Theme.Palette.text)
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, Theme.Space.xs)
            .background(Capsule().fill(Theme.Palette.surfaceRaised))
            .overlay(Capsule().strokeBorder(Theme.Palette.border))
            .accessibilityLabel("Stage: \(status.label)")
    }
}
