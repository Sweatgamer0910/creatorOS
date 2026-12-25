//
//  TeleprompterControls.swift
//  CreatorOS
//
//  Close and mirror at the top; play/pause, restart, text size, speed and
//  the time left at the bottom. While reading they fold away to one small
//  pause button so nothing pulls the eye from the text; a tap on the text
//  brings them back. Liquid Glass (DESIGN.md rule 5: the teleprompter
//  controls are one of its four places), solid under Reduce Transparency.
//

import SwiftUI

struct TeleprompterControls: View {
    let isPlaying: Bool
    /// False while reading: only the small pause button shows.
    let isExpanded: Bool
    @Binding var speed: Double
    @Binding var fontSize: Double
    @Binding var isMirrored: Bool
    let canPlay: Bool
    /// Seconds to the end at the current speed, for any moment.
    let remaining: (Date) -> TimeInterval
    let onPlayPause: () -> Void
    let onRestart: () -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        StudioGlassContainer(spacing: Theme.Space.base) {
            ZStack(alignment: .bottomTrailing) {
                if isExpanded {
                    VStack {
                        topBar
                        Spacer()
                        bottomPanel
                    }
                    .transition(.opacity)
                } else {
                    collapsedPause
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.8, anchor: .bottomTrailing)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(Theme.Space.base)
        }
        .animation(reduceMotion ? nil : Theme.Motion.premiumOut, value: isExpanded)
        // Fixed-size glass controls; past this, the Large Content Viewer.
        .dynamicTypeSize(...Theme.Filming.largestControlText)
    }

    // MARK: Collapsed

    private var collapsedPause: some View {
        Button(action: onPlayPause) {
            Image(systemName: "pause.fill")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .frame(width: Theme.Teleprompter.collapsedButton, height: Theme.Teleprompter.collapsedButton)
                .contentShape(Circle())
                .studioGlass(.regular, in: Circle(), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer { Label("Pause", systemImage: "pause.fill") }
        .accessibilityLabel("Pause")
        .accessibilityHint("Tap the text to show all the controls")
    }

    // MARK: Expanded

    private var topBar: some View {
        HStack {
            glassIcon("xmark", label: "Close teleprompter", action: onClose)
            Spacer()
            glassIcon(
                "arrow.left.and.right.righttriangle.left.righttriangle.right",
                label: "Mirror text",
                isOn: isMirrored
            ) { isMirrored.toggle() }
            .accessibilityHint("Flips the text for use with a teleprompter mirror")
        }
    }

    private var bottomPanel: some View {
        VStack(spacing: Theme.Space.md) {
            HStack(spacing: Theme.Space.base) {
                iconButton("backward.end.fill", label: "Back to start", action: onRestart)
                Spacer()
                iconButton("textformat.size.smaller", label: "Smaller text") {
                    fontSize = max(fontSize - Theme.Teleprompter.fontStep, Theme.Teleprompter.fontSizes.lowerBound)
                }
                .disabled(fontSize <= Theme.Teleprompter.fontSizes.lowerBound)
                playButton
                iconButton("textformat.size.larger", label: "Larger text") {
                    fontSize = min(fontSize + Theme.Teleprompter.fontStep, Theme.Teleprompter.fontSizes.upperBound)
                }
                .disabled(fontSize >= Theme.Teleprompter.fontSizes.upperBound)
                Spacer()
                // Balances the restart button so play stays centered.
                Color.clear.frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
            }
            speedSlider
            if canPlay {
                TimeLeft(remaining: remaining)
            }
        }
        .padding(Theme.Space.base)
        .studioGlass(.regular, in: RoundedRectangle(cornerRadius: Theme.Radius.xxl))
    }

    private var playButton: some View {
        Button(action: onPlayPause) {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.onAccent)
                .frame(minWidth: Theme.Size.minTapTarget * 1.5, minHeight: Theme.Size.minTapTarget * 1.5)
                .background(Circle().fill(canPlay ? Theme.Palette.accent : Theme.Palette.border))
        }
        .disabled(!canPlay)
        .accessibilityLabel(isPlaying ? "Pause" : "Play")
    }

    private var speedSlider: some View {
        HStack(spacing: Theme.Space.sm) {
            Image(systemName: "tortoise")
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            Slider(value: $speed, in: Theme.Teleprompter.speeds)
                .accessibilityLabel("Scroll speed")
                .accessibilityValue(speedMultiplier)
            Image(systemName: "hare")
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            Text(speedMultiplier)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .monospacedDigit()
                .accessibilityHidden(true)
        }
    }

    /// Speed relative to the default, for example "1.5×".
    private var speedMultiplier: String {
        (speed / Theme.Teleprompter.defaultSpeed).formatted(.number.precision(.fractionLength(1))) + "×"
    }

    private func iconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
        }
        .accessibilityShowsLargeContentViewer { Label(label, systemImage: systemImage) }
        .accessibilityLabel(label)
    }

    private func glassIcon(
        _ systemImage: String, label: String, isOn: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(Theme.Font.h3)
                .foregroundStyle(isOn ? Theme.Palette.accent : Theme.Palette.text)
                .frame(width: Theme.Teleprompter.collapsedButton, height: Theme.Teleprompter.collapsedButton)
                .contentShape(Circle())
                .studioGlass(.regular, in: Circle(), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer { Label(label, systemImage: systemImage) }
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// "About 1:20 left at this speed". Ticks once a second while reading.
private struct TimeLeft: View {
    let remaining: (Date) -> TimeInterval

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let label = TeleprompterModel.remainingLabel(remaining(context.date))
            Label(label, systemImage: "clock")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(label + ". An estimate.")
        }
    }
}

#Preview("Expanded") {
    @Previewable @State var speed = Theme.Teleprompter.defaultSpeed
    @Previewable @State var fontSize = Theme.Teleprompter.defaultFontSize
    @Previewable @State var mirrored = false
    TeleprompterControls(
        isPlaying: false,
        isExpanded: true,
        speed: $speed,
        fontSize: $fontSize,
        isMirrored: $mirrored,
        canPlay: true,
        remaining: { _ in 83 },
        onPlayPause: {},
        onRestart: {},
        onClose: {}
    )
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}

#Preview("Reading: collapsed") {
    @Previewable @State var speed = Theme.Teleprompter.defaultSpeed
    @Previewable @State var fontSize = Theme.Teleprompter.defaultFontSize
    @Previewable @State var mirrored = false
    TeleprompterControls(
        isPlaying: true,
        isExpanded: false,
        speed: $speed,
        fontSize: $fontSize,
        isMirrored: $mirrored,
        canPlay: true,
        remaining: { _ in 83 },
        onPlayPause: {},
        onRestart: {},
        onClose: {}
    )
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
