//
//  TakeCheckReportView.swift
//  CreatorOS
//
//  The result of a Take Check: a labeled summary, then one card per script
//  section with its pace, skipped lines, ad-libs and long pauses. Every
//  time is a button that plays the take from there. Each section can be
//  marked as this take's best, and the summary can go to the room.
//

import SwiftUI

struct TakeCheckReportView: View {
    let report: TakeReport
    let model: TakeCheckModel
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            TakeCheckSummaryCard(report: report)
            if !report.followsScript {
                Text("Hardly any of the script was heard in this take. If you read a different version, update the script and check again.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(report.sections) { section in
                TakeSectionCard(
                    result: section,
                    isBest: model.isBest(section.section),
                    otherBest: otherBestLabel(for: section.section),
                    onToggleBest: { model.toggleBest(section.section) },
                    onSeek: onSeek
                )
            }
            if model.canSend {
                SendToRoom(model: model)
            }
        }
    }

    /// "Take 1 is marked best for this section."
    private func otherBestLabel(for section: ScriptSection) -> String? {
        guard let other = model.otherBest(for: section) else { return nil }
        let takes = model.library.takes(for: other.roomID)
        guard let index = takes.firstIndex(where: { $0.id == other.id }) else { return nil }
        return "Take \(index + 1) is marked best for this section. Marking this one moves it here."
    }
}

// MARK: - Summary

private struct TakeCheckSummaryCard: View {
    let report: TakeReport

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            InsightBadge(kind: .fact, confidence: .medium)
            HStack(alignment: .top, spacing: Theme.Space.base) {
                Stat(value: report.wordsPerMinute.map(String.init) ?? "–", label: "words per min")
                Stat(value: "\(report.skippedCount)", label: report.skippedCount == 1 ? "line skipped" : "lines skipped")
                Stat(value: "\(report.addedCount)", label: report.addedCount == 1 ? "ad-lib" : "ad-libs")
                Stat(value: "\(report.pauseCount)", label: report.pauseCount == 1 ? "long pause" : "long pauses")
            }
            Text("From an automatic transcript made on this iPhone. A misheard word can look like a skip or an ad-lib, so listen before you reshoot.")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private struct Stat: View {
        let value: String
        let label: String

        var body: some View {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(value)
                    .font(Theme.Font.h2.monospacedDigit())
                    .foregroundStyle(Theme.Palette.text)
                Text(label)
                    .font(Theme.Font.muted)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Sections

private struct TakeSectionCard: View {
    let result: TakeReport.SectionResult
    let isBest: Bool
    let otherBest: String?
    let onToggleBest: () -> Void
    let onSeek: (TimeInterval) -> Void

    private var isClean: Bool { result.skipped.isEmpty && result.added.isEmpty && result.pauses.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            header
            if !result.isInTake {
                Text("Not in this take.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
            } else {
                Text(paceText)
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.text)
                    .accessibilityLabel(paceAccessibility)
                if isClean {
                    Label("Every line read, no long pauses.", systemImage: "checkmark.circle")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.teal)
                }
                findings
            }
            if let otherBest {
                Text(otherBest)
                    .font(Theme.Font.muted)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var header: some View {
        HStack(spacing: Theme.Space.sm) {
            SectionHeader(result.section.title)
            Spacer()
            if let start = result.start {
                TimestampButton(seconds: start, onSeek: onSeek)
            }
            Button(action: onToggleBest) {
                Image(systemName: isBest ? "star.fill" : "star")
                    .foregroundStyle(isBest ? Theme.Palette.text : Theme.Palette.textMuted)
                    .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
            }
            .accessibilityLabel("Best take for the \(result.section.title.lowercased())")
            .accessibilityAddTraits(isBest ? .isSelected : [])
            .sensoryFeedback(trigger: isBest) { _, isBest in isBest ? .success : nil }
        }
    }

    @ViewBuilder
    private var findings: some View {
        if !result.skipped.isEmpty {
            FindingList(title: "Skipped") {
                ForEach(result.skipped) { line in
                    FindingRow(text: "\u{201C}\(line.text)\u{201D}", seconds: line.at, onSeek: onSeek)
                }
            }
        }
        if !result.added.isEmpty {
            FindingList(title: "Added") {
                ForEach(result.added) { line in
                    FindingRow(text: "\u{201C}\(line.text)\u{201D}", seconds: line.start, isItalic: true, onSeek: onSeek)
                }
            }
        }
        if !result.pauses.isEmpty {
            FindingList(title: "Long pauses") {
                ForEach(result.pauses) { pause in
                    FindingRow(
                        text: "\(TakeCheckSummary.seconds(pause.duration)) of silence",
                        seconds: pause.start, onSeek: onSeek
                    )
                }
            }
        }
    }

    private var paceText: String {
        guard let pace = result.wordsPerMinute else { return "Too short to time" }
        return "\(pace) wpm"
    }

    private var paceAccessibility: String {
        guard let pace = result.wordsPerMinute else { return "Too short to time" }
        return "\(pace) words per minute"
    }
}

private struct FindingList<Rows: View>: View {
    let title: String
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title)
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textMuted)
            rows
        }
    }
}

private struct FindingRow: View {
    let text: String
    let seconds: TimeInterval?
    var isItalic = false
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
            Text(text)
                .font(isItalic ? Theme.Font.body.italic() : Theme.Font.body)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let seconds {
                TimestampButton(seconds: seconds, onSeek: onSeek)
            }
        }
    }
}

/// "1:05": plays the take from there.
struct TimestampButton: View {
    let seconds: TimeInterval
    let onSeek: (TimeInterval) -> Void

    var body: some View {
        Button { onSeek(seconds) } label: {
            Label(TakeCheckSummary.time(seconds), systemImage: "play.fill")
                .labelStyle(.titleAndIcon)
                .font(Theme.Font.mono)
                .foregroundStyle(Theme.Palette.text)
                .padding(.horizontal, Theme.Space.sm)
                .frame(minHeight: Theme.Size.minTapTarget)
                .background(Capsule().fill(Theme.Palette.surfaceRaised).padding(.vertical, Theme.Space.sm))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Play from \(TakeCheckSummary.time(seconds))")
    }
}

// MARK: - Send

private struct SendToRoom: View {
    let model: TakeCheckModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            if model.sentSummary != nil && !model.hasUnsentChanges {
                Label("Sent to the room", systemImage: "checkmark.circle.fill")
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.teal)
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget)
            } else {
                Button {
                    Task { await model.send() }
                } label: {
                    Label(
                        model.isSending ? "Sending…" : (model.sentSummary == nil ? "Send to Room" : "Send Update to Room"),
                        systemImage: Teammate.director.systemImage
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .disabled(model.isSending)
            }
            Text("The Director posts this summary to the room as a Fact: counts, times and the script's own lines. What you said, the transcript and the video stay on this iPhone.")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview("Report") {
    @Previewable @State var model = TakeCheckModel(
        take: SampleData.takes[0], takeNumber: 1, script: SampleData.scripts[0],
        library: .device, onSend: { _ in }
    )
    ScrollView {
        if let report = model.report {
            TakeCheckReportView(report: report, model: model, onSeek: { _ in })
                .padding(Theme.Space.base)
        }
    }
    .background(Theme.Palette.background)
    .task { await model.show(transcript: SampleData.takeWords) }
    .preferredColorScheme(.dark)
}
