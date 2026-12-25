//
//  WidgetStageTrack.swift
//  CreatorOSWidget
//
//  The Stage Track inside a widget. In full color it's the app's track:
//  teal done, amber current, `border` to come. Tinted and clear Home
//  Screens and the Lock Screen render it in one or two tones, so there it
//  says the same thing by shape: done stages are solid, the current one is
//  solid, taller and in the accent group, and stages to come are faint.
//

import SwiftUI
import WidgetKit

struct WidgetStageTrack: View {
    let stage: PipelineStatus
    /// Lock Screen: thinner.
    var isAccessory = false
    /// The current stage's name under the track (medium widget).
    var showsName = false

    @Environment(\.widgetRenderingMode) private var renderingMode

    private static let stages = PipelineStatus.allCases
    private var currentIndex: Int { Self.stages.firstIndex(of: stage) ?? 0 }
    private var isFullColor: Bool { renderingMode == .fullColor }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(alignment: .center, spacing: Theme.StageTrack.gap) {
                ForEach(Array(Self.stages.enumerated()), id: \.element) { index, each in
                    segment(index: index, segment: each)
                }
            }
            .frame(height: currentHeight)
            if showsName {
                Text(stage.label)
                    .font(Theme.Font.muted.weight(.semibold))
                    .foregroundStyle(Theme.Palette.text)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stage: \(stage.label), \(currentIndex + 1) of \(Self.stages.count)")
    }

    @ViewBuilder
    private func segment(index: Int, segment: PipelineStatus) -> some View {
        if isFullColor {
            Capsule()
                .fill(StageTrack.color(for: segment, current: stage))
                .frame(height: height)
        } else {
            let isDone = stage == .published || index < currentIndex
            let isCurrent = index == currentIndex && stage != .published
            // One tone: the system tints it; the opacity and height carry
            // the meaning. Only the current stage joins the accent group.
            let capsule = Capsule()
                .fill(Theme.Palette.text)
                .opacity(isDone || isCurrent ? 1 : Theme.Widget.upcomingOpacity)
                .frame(height: isCurrent ? currentHeight : height)
            if isCurrent {
                capsule.widgetAccentable()
            } else {
                capsule
            }
        }
    }

    private var height: CGFloat {
        isAccessory ? Theme.Widget.accessoryTrackHeight : Theme.Widget.trackHeight
    }

    private var currentHeight: CGFloat {
        guard !isFullColor else { return height }
        return isAccessory ? Theme.Widget.accessoryTrackCurrentHeight : Theme.Widget.trackCurrentHeight
    }
}
