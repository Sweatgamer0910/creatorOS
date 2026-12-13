//
//  CaptureEngine.swift
//  CreatorOS
//
//  The AVFoundation side of filming: one capture session with a camera, a
//  microphone, a movie file output for the take and a low-rate frame output
//  for the sharpness hint. Everything that touches the session runs on one
//  serial queue, as AVFoundation expects; FilmingModel talks to it with
//  async calls and gets results back through callbacks.
//

import AVFoundation
import Vision

nonisolated final class CaptureEngine: NSObject, @unchecked Sendable {

    enum EngineError: LocalizedError {
        case noCamera
        case noMicrophone
        case cantConfigure

        var errorDescription: String? {
            switch self {
            case .noCamera: "This device has no camera CreatorOS can use."
            case .noMicrophone: "No microphone is available right now."
            case .cantConfigure: "The camera couldn't start. Close Filming and try again."
            }
        }
    }

    /// What a quick Vision look at one frame found. Both are 0 to 1 and
    /// nil when there was nothing to measure (no face in frame, or the
    /// check isn't available on this iPhone).
    struct FrameCheck: Sendable {
        /// Vision's face capture quality: sharpness, light and pose.
        var faceQuality: Float?
        /// How likely the lens is smudged (iOS 26 and A14 or later).
        var smudge: Float?
    }

    let session = AVCaptureSession()

    /// Called on the capture queue when a take finishes (or fails).
    var onRecordingFinished: (@Sendable (Result<URL, Error>) -> Void)?
    /// Called about once a second while frame checks are on.
    var onFrameCheck: (@Sendable (FrameCheck) -> Void)?

    private let queue = DispatchQueue(label: "CreatorOS.CaptureEngine")
    private let frameQueue = DispatchQueue(label: "CreatorOS.CaptureEngine.frames")
    private let movieOutput = AVCaptureMovieFileOutput()
    private let frameOutput = AVCaptureVideoDataOutput()
    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?

    // Read and written on `frameQueue` only.
    private var checksFrames = true
    private var lastCheck = Date.distantPast
    private var isChecking = false

    /// How often a frame is checked for sharpness.
    private static let checkInterval: TimeInterval = 1

    // MARK: Setup

    /// Connects the camera at `position` and the current microphone.
    func configure(position: AVCaptureDevice.Position) async throws {
        try await onQueue { [self] in
            session.beginConfiguration()
            defer { session.commitConfiguration() }

            // The app sets up AVAudioSession itself (FilmingModel), so the
            // microphone the creator picks is the one that records.
            session.automaticallyConfiguresApplicationAudioSession = false
            session.usesApplicationAudioSession = true
            if session.canSetSessionPreset(.high) {
                session.sessionPreset = .high
            }

            try attachCamera(at: position)
            try attachMicrophone()

            if session.outputs.isEmpty {
                guard session.canAddOutput(movieOutput) else { throw EngineError.cantConfigure }
                session.addOutput(movieOutput)
                frameOutput.alwaysDiscardsLateVideoFrames = true
                frameOutput.setSampleBufferDelegate(self, queue: frameQueue)
                // The sharpness hint is a nice-to-have: without it, filming
                // still works.
                if session.canAddOutput(frameOutput) {
                    session.addOutput(frameOutput)
                }
            }
            orientConnections()
        }
    }

    func start() async {
        try? await onQueue { [self] in
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() async {
        try? await onQueue { [self] in
            if movieOutput.isRecording { movieOutput.stopRecording() }
            if session.isRunning { session.stopRunning() }
        }
    }

    /// Front to back or back to front. Not while recording.
    func switchCamera(to position: AVCaptureDevice.Position) async throws {
        try await onQueue { [self] in
            guard !movieOutput.isRecording else { return }
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            let previous = videoInput
            if let previous { session.removeInput(previous) }
            do {
                try attachCamera(at: position)
            } catch {
                if let previous, session.canAddInput(previous) {
                    session.addInput(previous)
                    videoInput = previous
                }
                throw error
            }
            orientConnections()
        }
    }

    /// The creator picked another microphone: reconnect the audio input so
    /// the session follows the new route.
    func reconnectMicrophone() async {
        try? await onQueue { [self] in
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            if let audioInput { session.removeInput(audioInput) }
            audioInput = nil
            try? attachMicrophone()
        }
    }

    private static let cameraTypes: [AVCaptureDevice.DeviceType] = [
        .builtInWideAngleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInTrueDepthCamera,
    ]

    /// Whether this device has any camera to film with (the Simulator has none).
    /// Checked before asking for permission, so nobody is asked for access
    /// to a camera that isn't there.
    static var hasCamera: Bool {
        !AVCaptureDevice.DiscoverySession(deviceTypes: cameraTypes, mediaType: .video, position: .unspecified)
            .devices.isEmpty
    }

    private func attachCamera(at position: AVCaptureDevice.Position) throws {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: Self.cameraTypes,
            mediaType: .video,
            position: position
        )
        guard let device = discovery.devices.first else { throw EngineError.noCamera }
        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else { throw EngineError.cantConfigure }
        session.addInput(input)
        videoInput = input

        // Keep the face in focus and exposed as the creator moves.
        try? device.lockForConfiguration()
        if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
        if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
        device.unlockForConfiguration()
    }

    private func attachMicrophone() throws {
        guard let device = AVCaptureDevice.default(for: .audio) else { throw EngineError.noMicrophone }
        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else { throw EngineError.cantConfigure }
        session.addInput(input)
        audioInput = input
    }

    /// The app is portrait-only: record and analyze upright portrait video.
    private func orientConnections() {
        guard let device = videoInput?.device else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        let angle = coordinator.videoRotationAngleForHorizonLevelCapture
        for connection in [movieOutput.connection(with: .video), frameOutput.connection(with: .video)].compactMap({ $0 })
        where connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }
    }

    // MARK: Recording

    func startRecording(to url: URL) async {
        try? await onQueue { [self] in
            guard !movieOutput.isRecording else { return }
            movieOutput.startRecording(to: url, recordingDelegate: self)
        }
        setFrameChecks(enabled: false)
    }

    func stopRecording() async {
        try? await onQueue { [self] in
            if movieOutput.isRecording { movieOutput.stopRecording() }
        }
        setFrameChecks(enabled: true)
    }

    // MARK: Microphone level

    /// The current input level in decibels (0 is full scale, about -60 is
    /// silence), or nil if there's no audio flowing yet.
    func audioLevel() async -> Float? {
        try? await onQueue { [self] in
            movieOutput.connection(with: .audio)?.audioChannels.first?.averagePowerLevel
        }
    }

    // MARK: Plumbing

    private func setFrameChecks(enabled: Bool) {
        frameQueue.async { self.checksFrames = enabled }
    }

    private func onQueue<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try work() })
            }
        }
    }
}

// MARK: - Recording delegate

nonisolated extension CaptureEngine: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection], error: Error?
    ) {
        // AVFoundation can report an error and still have finished the file
        // (for example when storage ran low near the end).
        if let error {
            let finished = (error as NSError).userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? false
            onRecordingFinished?(finished ? .success(outputFileURL) : .failure(error))
        } else {
            onRecordingFinished?(.success(outputFileURL))
        }
    }
}

// MARK: - Sharpness hint

nonisolated extension CaptureEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard checksFrames, !isChecking, Date.now.timeIntervalSince(lastCheck) >= Self.checkInterval,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else { return }
        lastCheck = .now
        isChecking = true
        // Frames are already rotated upright (orientConnections); the front
        // camera's are mirrored like the preview.
        let orientation: CGImagePropertyOrientation = .up

        var check = FrameCheck()
        let faceRequest = VNDetectFaceCaptureQualityRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: orientation)
        if (try? handler.perform([faceRequest])) != nil {
            check.faceQuality = faceRequest.results?
                .compactMap(\.faceCaptureQuality)
                .max()
        }

        if #available(iOS 26.0, *) {
            let buffer = UncheckedPixelBuffer(pixelBuffer)
            Task {
                var withSmudge = check
                withSmudge.smudge = try? await DetectLensSmudgeRequest().perform(on: buffer.value, orientation: orientation).confidence
                self.finishCheck(withSmudge)
            }
        } else {
            finishCheck(check)
        }
    }

    private func finishCheck(_ check: FrameCheck) {
        frameQueue.async {
            self.isChecking = false
            self.onFrameCheck?(check)
        }
    }
}

/// CVPixelBuffer isn't Sendable; this one is only read by Vision after the
/// capture callback hands it over.
nonisolated private struct UncheckedPixelBuffer: @unchecked Sendable {
    let value: CVPixelBuffer
    init(_ value: CVPixelBuffer) { self.value = value }
}
