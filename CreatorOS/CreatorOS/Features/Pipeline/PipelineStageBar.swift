//
//  PipelineStageBar.swift
//  CreatorOS
//
//  The whole Pipeline at a glance: five segments drawn like the Stage
//  Track, each with its stage and how many videos are there. The stage on
//  screen is amber. Tapping a segment shows that stage; paging the board
//  moves the amber with it.
//

import SwiftUI

struct PipelineStageBar: View {
    let counts: [PipelineStatus: Int]
    /// The stage the board shows. Nil on the Schedule, where no one stage
    /// is on screen.
    let current: PipelineStatus?
    let onSelect: (PipelineStatus) -> Void

    var body: some View {
        // Names under the segments when they fit; at large text sizes the
        // counts stay and only the stage on screen is named.
        ViewThatFits(in: .horizontal) {
            segments(named: true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                segments(named: false)
                if let current {
                    Text(current.label)
                        .font(Theme.Font.caption.weight(.semibold))
                        .foregroundStyle(Theme.Palette.text)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, Theme.Space.base)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Stages")
    }

    private func segments(named: Bool) -> some View {
        HStack(alignment: .top, spacing: Theme.StageTrack.gap) {
            ForEach(PipelineStatus.allCases) { stage in
                StageSegment(
                    stage: stage,
                    count: counts[stage] ?? 0,
                    isCurrent: stage == current,
                    named: named,
                    onSelect: { onSelect(stage) }
                )
            }
        }
    }
}

private struct StageSegment: View {
    let stage: PipelineStatus
    let count: Int
    let isCurrent: Bool
    let named: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: Theme.Space.xs) {
                Capsule()
                    .fill(isCurrent ? Theme.Palette.accent : Theme.Palette.border)
                    .frame(height: Theme.StageTrack.interactiveHeight)
                if named {
                    Text(stage.label)
                        .font(Theme.Font.muted.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? Theme.Palette.text : Theme.Palette.textMuted)
                        .fixedSize()
                }
                Text(count.formatted())
                    .font(Theme.Font.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(count == 0 ? Theme.Palette.textMuted : Theme.Palette.text)
                    .numericChange(Double(count))
                    .fixedSize()
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(stage.label), \(count) \(count == 1 ? "video" : "videos")")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityHint("Shows this stage")
    }
}

#Preview("Stage bar") {
    @Previewable @State var current = PipelineStatus.filming
    let counts = PipelineSchedule.counts(SampleData.pipeline)
    VStack(spacing: Theme.Space.xl) {
        PipelineStageBar(counts: counts, current: current) { current = $0 }
        PipelineStageBar(counts: counts, current: nil) { _ in }
    }
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
