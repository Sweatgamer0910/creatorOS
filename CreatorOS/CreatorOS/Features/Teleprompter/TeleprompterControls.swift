//
//  TeleprompterControls.swift
//  CreatorOS
//
//  Close and mirror at the top; play/pause, restart, text size and speed at
//  the bottom. The controls dim while the script scrolls so they don't
//  pull the eye from the text.
//

import SwiftUI

struct TeleprompterControls: View {
    let isPlaying: Bool
    @Binding var speed: Double
    @Binding var fontSize: Double
    @Binding var isMirrored: Bool
    let canPlay: Bool
    let onPlayPause: () -> Void
    let onRestart: () -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    /// Dimmed controls fall to about 2.9:1 contrast, so they stay at full
    /// strength for anyone who asked for less transparency or more contrast.
    private var dimsWhilePlaying: Bool {
        isPlaying && !reduceTransparency && contrast != .increased
    }

    var body: some View {
        VStack {
            topBar
            Spacer()
            bottomPanel
        }
        .padding(Theme.Space.base)
        .opacity(dimsWhilePlaying ? Theme.Teleprompter.playingControlsOpacity : 1)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: isPlaying)
    }

    private var topBar: some View {
        HStack {
            iconButton("xmark", label: "Close teleprompter", action: onClose)
            Spacer()
            Button {
                isMirrored.toggle()
            } label: {
                Image(systemName: "arrow.left.and.right.righttriangle.left.righttriangle.right")
                    .font(Theme.Font.h3)
                    .foregroundStyle(isMirrored ? Theme.Palette.accent : Theme.Palette.text)
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
            .accessibilityLabel("Mirror text")
            .accessibilityAddTraits(isMirrored ? .isSelected : [])
            .accessibilityHint("Flips the text for use with a teleprompter mirror")
            .sensoryFeedback(.selection, trigger: isMirrored)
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
        }
        .cardSurface()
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
                .font(Theme.Font.mono)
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
        .accessibilityLabel(label)
    }
}

#Preview {
    @Previewable @State var speed = Theme.Teleprompter.defaultSpeed
    @Previewable @State var fontSize = Theme.Teleprompter.defaultFontSize
    @Previewable @State var mirrored = false
    TeleprompterControls(
        isPlaying: false,
        speed: $speed,
        fontSize: $fontSize,
        isMirrored: $mirrored,
        canPlay: true,
        onPlayPause: {},
        onRestart: {},
        onClose: {}
    )
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
