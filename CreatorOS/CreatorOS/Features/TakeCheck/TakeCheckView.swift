//
//  TakeCheckView.swift
//  CreatorOS
//
//  One take: its video on top and, below, Take Check. On iOS 26 the take
//  is transcribed on this iPhone and compared with the script line by
//  line: skipped lines, ad-libs, pace per section and long pauses, each
//  with a timestamp that jumps the video there. The creator marks the best
//  take per section and can send the summary to the room. Older systems
//  still play the take and say why Take Check isn't available.
//

import AVKit
import SwiftUI

struct TakeCheckView: View {
    @State private var model: TakeCheckModel
    @State private var player: AVPlayer
    /// Where the player is, polled for the timeline's playhead.
    @State private var currentTime: TimeInterval = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        take: FilmingTake,
        takeNumber: Int,
        script: Script?,
        library: TakeLibrary,
        onSend: ((NewContribution) async throws -> Void)?
    ) {
        _model = State(initialValue: TakeCheckModel(
            take: take, takeNumber: takeNumber, script: script, library: library, onSend: onSend
        ))
        _player = State(initialValue: AVPlayer(url: library.url(for: take)))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VideoPlayer(player: player)
                    .containerRelativeFrame(.vertical) { height, _ in height * Theme.TakeCheck.playerHeight }
                    .background(Color.black)
                    .accessibilityLabel("Take \(model.takeNumber)")
                if let report = model.report {
                    TakeTimelineView(report: report, duration: model.take.duration, currentTime: currentTime) { time, isMark in
                        if isMark { seek(to: time) } else { scrub(to: time) }
                    }
                    .padding(.horizontal, Theme.Space.base)
                    .padding(.vertical, Theme.Space.sm)
                    .transition(.opacity)
                }
                ScrollView {
                    content
                        .padding(Theme.Space.base)
                        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.phase)
                }
            }
            .studioSheet(.full)
            .navigationTitle("Take \(model.takeNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task { await model.load() }
            .task { await followPlayhead() }
            .onDisappear { player.pause() }
            .alert("Take Check", isPresented: errorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(model.errorMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .loading:
            ProgressView()
                .tint(Theme.Palette.textMuted)
                .frame(maxWidth: .infinity)
                .padding(Theme.Space.xl)
        case .noScript:
            TakeCheckNote(
                systemImage: "text.alignleft",
                title: "No script to check against",
                message: "Take Check compares a take with this video's script. Write the script in Script Studio, then come back."
            )
        case .unavailable(let reason):
            TakeCheckNote(systemImage: "waveform.slash", title: "Take Check isn't available", message: reason)
        case .idle:
            TakeCheckIntro { Task { await model.check() } }
        case .working(let status, let progress):
            TakeCheckProgress(status: status, progress: progress)
        case .failed(let message):
            TakeCheckNote(systemImage: "exclamationmark.triangle", title: "Couldn't check this take", message: message)
            Button("Try Again", systemImage: "arrow.clockwise") { Task { await model.check() } }
                .buttonStyle(.creatorSecondary)
        case .ready(let report):
            TakeCheckReportView(report: report, model: model, onSeek: seek)
        }
    }

    /// Plays from just before a moment in the take.
    private func seek(to seconds: TimeInterval) {
        let time = CMTime(seconds: max(0, seconds - Theme.TakeCheck.seekLeadIn), preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        player.play()
    }

    /// Shows exactly this moment, without playing: for dragging along the
    /// timeline.
    private func scrub(to seconds: TimeInterval) {
        player.pause()
        let time = CMTime(seconds: max(0, seconds), preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = seconds
    }

    /// Ten times a second is smooth enough for a playhead and costs nothing.
    private func followPlayhead() async {
        while !Task.isCancelled {
            let seconds = player.currentTime().seconds
            if seconds.isFinite, abs(seconds - currentTime) > 0.01 { currentTime = seconds }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

// MARK: - States before the report

/// Explains Take Check before it runs, with the screen's one primary action.
private struct TakeCheckIntro: View {
    let onCheck: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Label("Take Check", systemImage: "text.badge.checkmark")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
            Text("Compare this take with the script: lines you skipped, lines you added, your pace in each section and long pauses. Tap any time to jump there.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onCheck) {
                Label("Check Take", systemImage: "waveform")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.creatorPrimary)
            Text("Transcribed on this iPhone. The video and its audio aren't uploaded.")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

private struct TakeCheckProgress: View {
    let status: String
    let progress: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(status)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
            if let progress {
                ProgressView(value: progress)
                    .tint(Theme.Palette.teal)
                    .accessibilityValue("\(Int(progress * 100)) percent")
            } else {
                ProgressView()
                    .tint(Theme.Palette.textMuted)
            }
            Text("This stays on your iPhone. Keep the app open until it's done.")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

/// A quiet card for "can't check" states. They teach, never dead-end.
private struct TakeCheckNote: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Label(title, systemImage: systemImage)
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
            Text(message)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

#Preview("Take Check") {
    TakeCheckView(
        take: SampleData.takes[0], takeNumber: 1, script: SampleData.scripts[0],
        library: .device, onSend: { _ in }
    )
    .preferredColorScheme(.dark)
}
