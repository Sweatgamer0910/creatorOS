//
//  TakeTimeline.swift
//  CreatorOS
//
//  One timeline under the take's player: a mark for every skipped line,
//  ad-lib and long pause, a divider where each section starts, and the
//  playhead. Each kind has its own lane. Tap or drag to go anywhere; a tap near a mark goes to the
//  mark (with the usual second of run-up). Marks differ by shape as well
//  as color: a triangle for a skipped line, a circle for an ad-lib, a
//  square for a pause, so they read without color. VoiceOver swipes up
//  and down to step between marks.
//

import SwiftUI

// MARK: - Rules

nonisolated enum TakeTimeline {

    enum Kind: String, Hashable, Sendable, CaseIterable {
        case skipped, added, pause

        var title: String {
            switch self {
            case .skipped: "Skipped"
            case .added: "Ad-lib"
            case .pause: "Pause"
            }
        }
    }

    struct Mark: Identifiable, Hashable, Sendable {
        let id: String
        let kind: Kind
        let time: TimeInterval
        let section: ScriptSection
        /// One line: the script's line, what was added, or the pause's length.
        let text: String

        /// "Skipped, 0:42: “It plugs straight into USB-C.”"
        var spoken: String {
            "\(kind.title), \(TakeCheckSummary.time(time)): \(text)"
        }
    }

    /// Every finding with a time, in order. A skipped line from a section
    /// that isn't in the take has no time and no mark (the counts above
    /// leave it out too).
    static func marks(from report: TakeReport) -> [Mark] {
        sorted(report.sections.flatMap(unsortedMarks(in:)))
    }

    /// One section's marks, in order: its findings list.
    static func marks(in section: TakeReport.SectionResult) -> [Mark] {
        sorted(unsortedMarks(in: section))
    }

    private static func unsortedMarks(in section: TakeReport.SectionResult) -> [Mark] {
        var marks: [Mark] = []
        if section.isInTake {
            for line in section.skipped {
                guard let at = line.at else { continue }
                marks.append(Mark(
                    id: "skipped-\(line.id)", kind: .skipped, time: at,
                    section: line.section, text: "\u{201C}\(line.text)\u{201D}"
                ))
            }
        }
        for line in section.added {
            marks.append(Mark(
                id: "added-\(line.id)", kind: .added, time: line.start,
                section: line.section, text: "\u{201C}\(line.text)\u{201D}"
            ))
        }
        for pause in section.pauses {
            marks.append(Mark(
                id: "pause-\(pause.id)", kind: .pause, time: pause.start,
                section: pause.section, text: "\(TakeCheckSummary.seconds(pause.duration)) of silence"
            ))
        }
        return marks
    }

    private static func sorted(_ marks: [Mark]) -> [Mark] {
        marks.sorted { ($0.time, $0.id) < ($1.time, $1.id) }
    }

    /// Where each section in the take starts, after the first: the dividers.
    static func dividers(from report: TakeReport) -> [TimeInterval] {
        Array(report.sectionsInTake.compactMap(\.start).sorted().dropFirst())
    }

    /// The mark closest to `time`, if it's within `tolerance` seconds.
    static func nearest(to time: TimeInterval, in marks: [Mark], within tolerance: TimeInterval) -> Mark? {
        marks
            .filter { abs($0.time - time) <= tolerance }
            .min { abs($0.time - time) < abs($1.time - time) }
    }

    /// The first mark after `time`, for "next".
    static func next(after time: TimeInterval, in marks: [Mark]) -> Mark? {
        marks.first { $0.time > time + epsilon }
    }

    /// The last mark before `time`, for "previous".
    static func previous(before time: TimeInterval, in marks: [Mark]) -> Mark? {
        marks.last { $0.time < time - epsilon }
    }

    /// The time at a point along a track `width` wide, clamped to the take.
    static func time(atX x: CGFloat, width: CGFloat, duration: TimeInterval) -> TimeInterval {
        guard width > 0, duration > 0 else { return 0 }
        return min(max(Double(x / width), 0), 1) * duration
    }

    /// Where `time` sits along the track, 0 to 1.
    static func fraction(of time: TimeInterval, duration: TimeInterval) -> CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(time / duration, 0), 1))
    }

    /// Marks closer than this count as "here" when stepping.
    private static let epsilon: TimeInterval = 0.05
}

// MARK: - Mark shapes

/// A triangle, circle or square, in the kind's color.
struct TakeMarkSymbol: View {
    let kind: TakeTimeline.Kind
    var size: CGFloat = Theme.TakeCheck.markSize

    var body: some View {
        Group {
            switch kind {
            case .skipped: TakeMarkTriangle().fill(color)
            case .added: Circle().fill(color)
            case .pause: Rectangle().fill(color)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    var color: Color { Self.color(for: kind) }

    static func color(for kind: TakeTimeline.Kind) -> Color {
        switch kind {
        case .skipped: Theme.TakeCheck.skippedColor
        case .added: Theme.TakeCheck.addedColor
        case .pause: Theme.TakeCheck.pauseColor
        }
    }
}

struct TakeMarkTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

// MARK: - Timeline

struct TakeTimelineView: View {
    let report: TakeReport
    let duration: TimeInterval
    let currentTime: TimeInterval
    /// Go to a moment: `isMark` plays from just before it.
    let onSeek: (TimeInterval, _ isMark: Bool) -> Void

    @State private var isDragging = false
    private var marks: [TakeTimeline.Mark] { TakeTimeline.marks(from: report) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.Palette.border)
                        .frame(height: Theme.TakeCheck.timelineTrack)
                    Capsule()
                        .fill(Theme.Palette.textMuted)
                        .frame(width: width * fraction(currentTime), height: Theme.TakeCheck.timelineTrack)
                    ForEach(TakeTimeline.dividers(from: report), id: \.self) { start in
                        Rectangle()
                            .fill(Theme.Palette.textMuted)
                            .frame(width: Theme.Stroke.hairline, height: Theme.TakeCheck.markSize * 3)
                            .offset(x: width * fraction(start))
                    }
                    ForEach(marks) { mark in
                        TakeMarkSymbol(kind: mark.kind)
                            .offset(
                                x: width * fraction(mark.time) - Theme.TakeCheck.markSize / 2,
                                y: lane(mark.kind)
                            )
                    }
                    Capsule()
                        .fill(Theme.Palette.text)
                        .frame(width: Theme.TakeCheck.playheadWidth, height: Theme.TakeCheck.timelineHeight * 0.7)
                        .offset(x: width * fraction(currentTime) - Theme.TakeCheck.playheadWidth / 2)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(seekGesture(width: width))
            }
            .frame(height: Theme.TakeCheck.timelineHeight)
            .accessibilityElement()
            .accessibilityLabel("Timeline")
            .accessibilityValue(accessibilityValue)
            .accessibilityHint(marks.isEmpty ? "" : "Swipe up or down to go to the next or previous mark")
            .accessibilityAdjustableAction { direction in
                let target = direction == .increment
                    ? TakeTimeline.next(after: currentTime, in: marks)
                    : TakeTimeline.previous(before: currentTime, in: marks)
                if let target { onSeek(target.time, true) }
            }
            TakeTimelineLegend(kinds: Set(marks.map(\.kind)))
        }
    }

    /// Each kind has its own lane, so marks at the same moment don't hide
    /// each other: skipped lines above the track, ad-libs on it, pauses below.
    private func lane(_ kind: TakeTimeline.Kind) -> CGFloat {
        switch kind {
        case .skipped: -Theme.TakeCheck.markSize
        case .added: 0
        case .pause: Theme.TakeCheck.markSize
        }
    }

    private func fraction(_ time: TimeInterval) -> CGFloat {
        TakeTimeline.fraction(of: time, duration: duration)
    }

    /// A drag scrubs to the exact moment; a tap near a mark goes to the mark.
    private func seekGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if abs(value.translation.width) > Theme.Space.xs { isDragging = true }
                if isDragging {
                    onSeek(TakeTimeline.time(atX: value.location.x, width: width, duration: duration), false)
                }
            }
            .onEnded { value in
                defer { isDragging = false }
                let time = TakeTimeline.time(atX: value.location.x, width: width, duration: duration)
                guard !isDragging else { return }
                let slop = width > 0 ? Double(Theme.TakeCheck.markHitSlop / width) * duration : 0
                if let mark = TakeTimeline.nearest(to: time, in: marks, within: slop) {
                    Haptics.selection()
                    onSeek(mark.time, true)
                } else {
                    onSeek(time, false)
                }
            }
    }

    private var accessibilityValue: String {
        let position = "\(TakeCheckSummary.time(currentTime)) of \(TakeCheckSummary.time(duration))"
        if let here = TakeTimeline.nearest(to: currentTime + Theme.TakeCheck.seekLeadIn, in: marks, within: Theme.TakeCheck.seekLeadIn) {
            return "\(position). \(here.spoken)"
        }
        return marks.isEmpty ? "\(position). No marks." : "\(position). \(marks.count) marks."
    }
}

/// "▲ Skipped  ● Ad-lib  ■ Pause", only for kinds this take has.
private struct TakeTimelineLegend: View {
    let kinds: Set<TakeTimeline.Kind>

    var body: some View {
        HStack(spacing: Theme.Space.md) {
            ForEach(TakeTimeline.Kind.allCases.filter(kinds.contains), id: \.self) { kind in
                HStack(spacing: Theme.Space.xs) {
                    TakeMarkSymbol(kind: kind, size: Theme.TakeCheck.markSize * 0.8)
                    Text(kind.title)
                        .font(Theme.Font.muted)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview("Timeline") {
    @Previewable @State var model = TakeCheckModel(
        take: SampleData.takes[0], takeNumber: 1, script: SampleData.scripts[0],
        library: .device, onSend: { _ in }
    )
    @Previewable @State var time: TimeInterval = 8
    VStack {
        if let report = model.report {
            TakeTimelineView(report: report, duration: SampleData.takes[0].duration, currentTime: time) { t, _ in
                time = t
            }
        }
    }
    .padding(Theme.Space.base)
    .background(Theme.Palette.background)
    .task { await model.show(transcript: SampleData.takeWords) }
    .preferredColorScheme(.dark)
}
