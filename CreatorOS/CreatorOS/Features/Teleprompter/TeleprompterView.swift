//
//  TeleprompterView.swift
//  CreatorOS
//
//  A full-screen, auto-scrolling read of the whole script. Tap the text to
//  play or pause, drag it to move back or forward. Speed, text size and
//  mirroring are remembered between sessions. The screen stays awake while
//  it's playing.
//

import SwiftUI
import UIKit

struct TeleprompterView: View {
    let script: Script

    @AppStorage("teleprompter.speed") private var speed = Theme.Teleprompter.defaultSpeed
    @AppStorage("teleprompter.fontSize") private var fontSize = Theme.Teleprompter.defaultFontSize
    @AppStorage("teleprompter.mirrored") private var isMirrored = false

    @State private var model = TeleprompterModel()
    @State private var contentHeight: Double = 0
    @State private var lastDragHeight: Double = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { proxy in
            let readingLine = proxy.size.height * Theme.Teleprompter.readingLine
            ZStack(alignment: .top) {
                Theme.Palette.background.ignoresSafeArea()

                if script.readableSections.isEmpty {
                    EmptyStateView(
                        systemImage: "text.alignleft",
                        title: "Nothing to read yet",
                        message: "Write at least one section of the script, then come back to read it here."
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    scrollingText(readingLine: readingLine)
                        // Exactly the screen: the text inside is taller and
                        // must not grow this, or the controls end up off-screen.
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                        .clipped()
                    ReadingLine()
                        .offset(y: readingLine)
                }

                TeleprompterControls(
                    isPlaying: model.isPlaying,
                    speed: speedBinding,
                    fontSize: $fontSize,
                    isMirrored: $isMirrored,
                    canPlay: !script.readableSections.isEmpty,
                    onPlayPause: togglePlayback,
                    onRestart: { model.restart() },
                    onClose: { dismiss() }
                )
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sensoryFeedback(.impact(weight: .light), trigger: model.isPlaying)
        .onChange(of: model.isPlaying, initial: true) { _, isPlaying in
            // Keep the screen on while reading; give the setting back after.
            UIApplication.shared.isIdleTimerDisabled = isPlaying
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    private func scrollingText(readingLine: Double) -> some View {
        TimelineView(.animation(paused: !model.isPlaying)) { context in
            let offset = min(model.offset(at: context.date, speed: speed), contentHeight)
            TeleprompterText(sections: script.readableSections, fontSize: fontSize)
                .onGeometryChange(for: Double.self, of: { $0.size.height }) { contentHeight = $0 }
                .padding(.top, readingLine)
                .offset(y: -offset)
                .onChange(of: contentHeight > 0 && offset >= contentHeight) { _, reachedEnd in
                    if reachedEnd && model.isPlaying {
                        model.pause(speed: speed, limit: contentHeight)
                    }
                }
        }
        .scaleEffect(x: isMirrored ? -1 : 1)
        .contentShape(Rectangle())
        .onTapGesture(perform: togglePlayback)
        .gesture(scrubGesture)
        .accessibilityAction(named: model.isPlaying ? "Pause" : "Play", togglePlayback)
    }

    /// Drag up to move forward, down to go back. Works while playing too.
    private var scrubGesture: some Gesture {
        DragGesture(minimumDistance: Theme.Space.sm)
            .onChanged { value in
                let delta = value.translation.height - lastDragHeight
                lastDragHeight = value.translation.height
                model.scrub(by: -delta, speed: speed, limit: contentHeight)
            }
            .onEnded { _ in
                lastDragHeight = 0
            }
    }

    /// Speed changes carry on from the current position.
    private var speedBinding: Binding<Double> {
        Binding(
            get: { speed },
            set: { newSpeed in
                model.rebase(speed: speed)
                speed = newSpeed
            }
        )
    }

    private func togglePlayback() {
        if model.isPlaying {
            model.pause(speed: speed, limit: contentHeight)
        } else {
            // At the end, play starts over rather than doing nothing.
            if contentHeight > 0 && model.offset(at: .now, speed: speed) >= contentHeight {
                model.restart()
            }
            model.play()
        }
    }
}

/// The script, section by section, at the reader's chosen size. Also the
/// script over the camera in Filming.
struct TeleprompterText: View {
    let sections: [(section: ScriptSection, text: String)]
    let fontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxl) {
            ForEach(sections, id: \.section) { item in
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text(item.section.title.uppercased())
                        .font(Theme.Font.eyebrow)
                        .tracking(1.5)
                        .foregroundStyle(Theme.Palette.textMuted)
                    Text(item.text)
                        .font(.system(size: fontSize, weight: .semibold))
                        .lineSpacing(fontSize * Theme.Teleprompter.lineSpacingRatio)
                        .foregroundStyle(Theme.Palette.text)
                }
            }
        }
        .padding(.horizontal, Theme.Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Full height, however long the script is; the parent scrolls it.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// A faint amber line marking where to read.
private struct ReadingLine: View {
    var body: some View {
        Rectangle()
            .fill(Theme.Palette.accent.opacity(0.5))
            .frame(height: 1)
            .padding(.horizontal, Theme.Space.sm)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#Preview("Teleprompter") {
    TeleprompterView(script: SampleData.scripts[0])
        .preferredColorScheme(.dark)
}

#Preview("Empty script") {
    TeleprompterView(script: SampleData.scripts[1])
        .preferredColorScheme(.dark)
}
