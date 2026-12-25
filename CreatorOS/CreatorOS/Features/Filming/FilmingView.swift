//
//  FilmingView.swift
//  CreatorOS
//
//  Record a take for a Video Room with the script floating over the
//  picture, near the front camera. Front/back camera, microphone picker
//  with a live level, a framing grid, and a sharpness hint before
//  recording. The volume buttons (and AirPods stem presses where the
//  system supports them) start and stop a take. Each take is saved to the
//  room with its length. Opened by the Director's "Start Filming".
//
//  An optional countdown (off, 3 or 10 seconds) runs before each take.
//  After a take, a bar over the camera offers Keep, Check (Take Check in a
//  sheet, without closing the camera) or Retake.
//

import SwiftUI
import UIKit

struct FilmingView: View {
    let script: Script?
    let library: TakeLibrary
    let onSendCheck: ((NewContribution) async throws -> Void)?

    @State private var model: FilmingModel
    @AppStorage("filming.showsGrid") private var showsGrid = true
    @AppStorage("filming.showsScript") private var showsScript = true
    @AppStorage(CountdownLength.storageKey) private var countdown = CountdownLength.three
    @State private var checking: FilmingTake?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        roomID: VideoRoom.ID,
        script: Script?,
        library: TakeLibrary,
        onSendCheck: ((NewContribution) async throws -> Void)? = nil
    ) {
        self.script = script
        self.library = library
        self.onSendCheck = onSendCheck
        _model = State(initialValue: FilmingModel(roomID: roomID, library: library))
    }

    private var readableScript: Script? {
        guard let script, !script.readableSections.isEmpty else { return nil }
        return script
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch model.phase {
            case .starting:
                ProgressView()
                    .tint(Theme.Palette.textMuted)
                    .accessibilityLabel("Starting the camera")
            case .ready:
                camera
            case .denied(let camera, let microphone):
                denied(camera: camera, microphone: microphone)
            case .unavailable(let reason):
                unavailable(reason)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task { await model.start() }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            Task { await model.stop() }
        }
        .onChange(of: model.phase == .ready, initial: true) { _, ready in
            // The screen stays on while filming.
            UIApplication.shared.isIdleTimerDisabled = ready
        }
        .onChange(of: scenePhase) { _, phase in
            // Leaving the app ends the take cleanly rather than losing it.
            if phase != .active && model.isRecording {
                Task { await model.stopRecording() }
            }
        }
        .sheet(item: $checking) { take in
            TakeCheckView(
                take: take,
                takeNumber: number(of: take),
                script: script,
                library: library,
                onSend: onSendCheck
            )
        }
        .alert("Filming", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: Camera

    private var camera: some View {
        ZStack {
            CameraPreview(session: model.engine.session)
                .ignoresSafeArea()
            if showsGrid {
                FramingGrid().ignoresSafeArea()
            }
            VStack(spacing: Theme.Space.md) {
                if showsScript, let readableScript {
                    // Right under the front camera, so reading keeps the
                    // eyes near the lens.
                    PromptOverlay(script: readableScript, isRecording: model.isRecording)
                        .containerRelativeFrame(.vertical) { height, _ in height * Theme.Filming.promptHeight }
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg))
                        .padding(.horizontal, Theme.Space.sm)
                }
                // One container, so neighbouring glass blends and the
                // controls read as one instrument over the picture.
                StudioGlassContainer {
                    VStack(spacing: Theme.Space.md) {
                        FilmingTopBar(
                            isRecording: model.isRecording,
                            startedAt: model.recordingStartedAt,
                            takeNumber: model.takes.count + 1,
                            hasScript: readableScript != nil,
                            countdown: $countdown,
                            showsGrid: $showsGrid,
                            showsScript: $showsScript,
                            onClose: { dismiss() }
                        )
                        .padding(.horizontal, Theme.Space.base)
                        Spacer()
                        if let remaining = model.countdown.remaining {
                            CountdownNumber(remaining: remaining)
                                .transition(.opacity)
                            Spacer()
                        }
                        if let take = model.reviewing, !model.isRecording, !model.countdown.isCounting {
                            TakeReviewBar(
                                take: take,
                                number: number(of: take),
                                onKeep: { model.keep() },
                                onCheck: { checking = take },
                                onRetake: { Task { await model.retake(countdown: countdown) } }
                            )
                            .padding(.horizontal, Theme.Space.base)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
                        } else if let hint = model.hint, !model.isRecording, !model.countdown.isCounting {
                            SharpnessHintCard(hint: hint)
                                .padding(.horizontal, Theme.Space.base)
                                .transition(.opacity)
                        }
                        FilmingBottomBar(model: model, countdown: countdown)
                            .padding(.horizontal, Theme.Space.lg)
                            .padding(.bottom, Theme.Space.base)
                    }
                }
                // Camera controls are a fixed size, like the Camera app's;
                // past this, a long press shows the Large Content Viewer.
                .dynamicTypeSize(...Theme.Filming.largestControlText)
            }
            .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.hint)
            .animation(reduceMotion ? nil : Theme.Motion.premiumOut, value: model.reviewing)
            .animation(reduceMotion ? nil : Theme.Motion.snappy, value: model.countdown.remaining)
        }
        .recordsOnCaptureButtons(isEnabled: model.phase == .ready && checking == nil) {
            Task { await model.primaryAction(countdown: countdown) }
        }
    }

    // MARK: Other states

    private func denied(camera: Bool, microphone: Bool) -> some View {
        let missing = [camera ? "camera" : nil, microphone ? "microphone" : nil].compactMap { $0 }
        return VStack {
            closeButton
            Spacer()
            EmptyStateView(
                systemImage: "video.slash",
                title: "Allow the \(missing.formatted(.list(type: .and)))",
                message: "CreatorOS films your takes on this iPhone and keeps them in this room. Turn on \(missing.formatted(.list(type: .and))) access for CreatorOS in Settings.",
                actionTitle: "Open Settings"
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Spacer()
        }
        .background(Theme.Palette.background)
    }

    private func unavailable(_ reason: String) -> some View {
        VStack {
            closeButton
            Spacer()
            EmptyStateView(
                systemImage: "video.slash",
                title: "The camera isn't available",
                message: "\(reason) You can still add a take you filmed elsewhere: choose Import from Photos in the room."
            )
            Spacer()
        }
        .background(Theme.Palette.background)
    }

    private var closeButton: some View {
        HStack {
            FilmingIconButton(systemImage: "xmark", label: "Close Filming") { dismiss() }
            Spacer()
        }
        .padding(Theme.Space.base)
    }

    // MARK: Helpers

    /// "Take 3": its place among this room's takes, oldest first.
    private func number(of take: FilmingTake) -> Int {
        (model.takes.firstIndex { $0.id == take.id } ?? max(0, model.takes.count - 1)) + 1
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

#Preview("Filming") {
    // The Simulator has no camera, so this shows the "isn't available"
    // state; on an iPhone it opens the camera.
    FilmingView(roomID: "r1", script: SampleData.scripts[0], library: .device)
        .preferredColorScheme(.dark)
}
