//
//  StageChip.swift
//  CreatorOS
//
//  A video's stage, drawn two ways: StageTrack (the app's signature, five
//  segments from Idea to Published) and StageChip (a small capsule).
//  Shared with the widget extension.
//

import SwiftUI

// MARK: - Stage Track

/// Five segments, Idea → Published, drawn the same way wherever a video
/// appears. Done stages are teal, the current one amber, upcoming ones
/// `border`. A published video is done throughout, so it's all teal:
/// amber means "do this", and there's nothing left to do.
///
/// - `compact`: a thin line under a row.
/// - `regular`: the track with the current stage's name.
/// - `interactive`: tap a stage to move the video there (44 pt targets).
struct StageTrack: View {
    enum Size { case compact, regular, interactive }

    let stage: PipelineStatus
    let size: Size
    private let onMove: ((PipelineStatus) -> Void)?

    /// A track that only shows the stage.
    init(stage: PipelineStatus, size: Size = .regular) {
        self.stage = stage
        self.size = size == .interactive ? .regular : size
        self.onMove = nil
    }

    /// The interactive track: tapping a stage calls `onMove` with it.
    init(stage: PipelineStatus, onMove: @escaping (PipelineStatus) -> Void) {
        self.stage = stage
        self.size = .interactive
        self.onMove = onMove
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// In a loading skeleton every segment is `border`, so no stage shows.
    @Environment(\.redactionReasons) private var redaction

    private static let stages = PipelineStatus.allCases
    private var position: Int { (Self.stages.firstIndex(of: stage) ?? 0) + 1 }

    var body: some View {
        content
            // The fill moves to the new stage; a cross-fade under Reduce Motion.
            .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: stage)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Stage: \(stage.label), \(position) of \(Self.stages.count)")
            .accessibilityHint(onMove == nil ? "" : "Actions move the video to another stage")
            .accessibilityActions {
                if let onMove {
                    ForEach(Self.stages.filter { $0 != stage }) { target in
                        Button("Move to \(target.label)") { onMove(target) }
                    }
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch size {
        case .compact:
            segments(height: Theme.StageTrack.compactHeight)
        case .regular:
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                segments(height: Theme.StageTrack.regularHeight)
                StageName(stage: stage)
            }
        case .interactive:
            InteractiveTrack(stage: stage, onMove: onMove ?? { _ in })
        }
    }

    private func segments(height: CGFloat) -> some View {
        HStack(spacing: Theme.StageTrack.gap) {
            ForEach(Self.stages) { each in
                Capsule()
                    .fill(redaction.isEmpty ? Self.color(for: each, current: stage) : Theme.Palette.border)
                    .frame(height: height)
            }
        }
    }

    /// Teal when done, amber when current, `border` when still to come.
    static func color(for segment: PipelineStatus, current: PipelineStatus) -> Color {
        let index = stages.firstIndex(of: segment) ?? 0
        let currentIndex = stages.firstIndex(of: current) ?? 0
        if current == .published || index < currentIndex { return Theme.Palette.teal }
        return index == currentIndex ? Theme.Palette.accent : Theme.Palette.border
    }
}

/// The current stage's name under a track.
private struct StageName: View {
    let stage: PipelineStatus

    var body: some View {
        Text(stage.label)
            .font(Theme.Font.caption.weight(.semibold))
            .foregroundStyle(Theme.Palette.text)
    }
}

/// Each segment is a 44 pt button. Stage names sit under their segments
/// when they fit; otherwise (large text) only the current one is named.
private struct InteractiveTrack: View {
    let stage: PipelineStatus
    let onMove: (PipelineStatus) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            segments(named: true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                segments(named: false)
                StageName(stage: stage)
            }
        }
    }

    private func segments(named: Bool) -> some View {
        HStack(alignment: .top, spacing: Theme.StageTrack.gap) {
            ForEach(PipelineStatus.allCases) { each in
                Button {
                    onMove(each)
                } label: {
                    VStack(spacing: Theme.Space.xs) {
                        Capsule()
                            .fill(StageTrack.color(for: each, current: stage))
                            .frame(height: Theme.StageTrack.interactiveHeight)
                        if named {
                            Text(each.label)
                                .font(Theme.Font.muted.weight(each == stage ? .semibold : .regular))
                                .foregroundStyle(each == stage ? Theme.Palette.text : Theme.Palette.textMuted)
                                .fixedSize()
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Stage chip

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

#Preview("Stage Track") {
    @Previewable @State var stage = PipelineStatus.filming
    VStack(alignment: .leading, spacing: Theme.Space.lg) {
        StageTrack(stage: .scripted, size: .compact)
        StageTrack(stage: stage)
        StageTrack(stage: stage) { stage = $0 }
        StageTrack(stage: .published)
    }
    .padding(Theme.Space.base)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
