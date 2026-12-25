//
//  FilmingModel.swift
//  CreatorOS
//
//  State for the Filming screen: camera and microphone permission, which
//  camera and microphone are in use, the live input level, the sharpness
//  hint, the countdown, and recording. A finished take goes straight into
//  the room's TakeLibrary with the duration read from the file, then waits
//  on screen for Keep, Check or Retake.
//

import AVFoundation
import Foundation
import Observation
import UIKit

@Observable
@MainActor
final class FilmingModel {

    enum Phase: Equatable {
        case starting
        /// The camera or microphone wasn't allowed.
        case denied(camera: Bool, microphone: Bool)
        /// No camera (the Simulator) or it couldn't start.
        case unavailable(String)
        case ready
    }

    /// One microphone the creator can pick.
    struct Microphone: Identifiable, Hashable {
        enum Kind: Hashable {
            case builtIn, wired, bluetooth, usb, other

            var systemImage: String {
                switch self {
                case .builtIn: "iphone"
                case .wired: "cable.connector"
                case .bluetooth: "airpods"
                case .usb: "mic.fill"
                case .other: "mic"
                }
            }
        }

        let id: String
        let name: String
        let kind: Kind
    }

    /// The hint shown before recording. It's a quick Vision look, not a
    /// measurement, so the screen labels it as a hypothesis.
    enum SharpnessHint: Equatable {
        case soft
        case smudged

        var title: String {
            switch self {
            case .soft: "The picture may be soft"
            case .smudged: "The lens may be smudged"
            }
        }

        var message: String {
            switch self {
            case .soft: "Your face looks blurry or dim to a quick Vision check. Check focus and light before you record."
            case .smudged: "A quick Vision check sees haze, like a fingerprint on the lens. Give it a wipe before you record."
            }
        }
    }

    let roomID: VideoRoom.ID
    let library: TakeLibrary

    private(set) var phase: Phase = .starting
    private(set) var position: AVCaptureDevice.Position = .front
    private(set) var microphones: [Microphone] = []
    private(set) var microphoneID: Microphone.ID?
    /// 0 (silence) to 1 (full scale), for the meter.
    private(set) var level: Double = 0
    private(set) var hint: SharpnessHint?
    private(set) var isRecording = false
    private(set) var recordingStartedAt: Date?
    private(set) var isSwitchingCamera = false
    /// The take just recorded, waiting for Keep, Check or Retake. It's
    /// already saved; Retake deletes it.
    private(set) var reviewing: FilmingTake?
    let countdown: FilmingCountdown
    var errorMessage: String?

    let engine = CaptureEngine()
    private var meterTask: Task<Void, Never>?
    private var routeTask: Task<Void, Never>?
    // Consecutive frame checks below or above the line, so one bad frame
    // doesn't flash the hint.
    private var lowReadings = 0
    private var goodReadings = 0

    /// Face capture quality below this counts as soft.
    private static let softFaceQuality: Float = 0.25
    /// Smudge confidence above this counts as smudged.
    private static let smudgeConfidence: Float = 0.9
    private static let readingsToShow = 3
    private static let readingsToHide = 2

    init(roomID: VideoRoom.ID, library: TakeLibrary, countdown: FilmingCountdown? = nil) {
        self.roomID = roomID
        self.library = library
        self.countdown = countdown ?? FilmingCountdown()
    }

    var takes: [FilmingTake] { library.takes(for: roomID) }

    var selectedMicrophone: Microphone? {
        microphones.first { $0.id == microphoneID }
    }

    // MARK: Lifecycle

    func start() async {
        guard phase != .ready else { return }
        guard CaptureEngine.hasCamera else {
            phase = .unavailable(CaptureEngine.EngineError.noCamera.localizedDescription)
            return
        }
        let camera = await Self.requestAccess(for: .video)
        let microphone = await Self.requestAccess(for: .audio)
        guard camera, microphone else {
            phase = .denied(camera: !camera, microphone: !microphone)
            return
        }

        do {
            try configureAudioSession()
            refreshMicrophones()
            engine.onRecordingFinished = { [weak self] result in
                Task { @MainActor [self] in self?.recordingFinished(result) }
            }
            engine.onFrameCheck = { [weak self] check in
                Task { @MainActor [self] in self?.apply(check) }
            }
            try await engine.configure(position: position)
            await engine.start()
            phase = .ready
            startMetering()
            watchRoute()
        } catch {
            phase = .unavailable(error.localizedDescription)
        }
    }

    func stop() async {
        countdown.cancel()
        meterTask?.cancel()
        routeTask?.cancel()
        await engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: Camera and microphone

    func switchCamera() async {
        guard !isRecording, !isSwitchingCamera else { return }
        isSwitchingCamera = true
        defer { isSwitchingCamera = false }
        let next: AVCaptureDevice.Position = position == .front ? .back : .front
        do {
            try await engine.switchCamera(to: next)
            position = next
            hint = nil
            lowReadings = 0
        } catch {
            errorMessage = "That camera isn't available right now."
        }
    }

    func selectMicrophone(_ microphone: Microphone) async {
        let session = AVAudioSession.sharedInstance()
        guard let port = session.availableInputs?.first(where: { $0.uid == microphone.id }) else {
            refreshMicrophones()
            return
        }
        do {
            try session.setPreferredInput(port)
            microphoneID = microphone.id
            await engine.reconnectMicrophone()
        } catch {
            errorMessage = "\(microphone.name) couldn't be used. Check that it's connected."
        }
    }

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        // Bluetooth headsets (AirPods included) only record through the
        // hands-free profile.
        try session.setCategory(.playAndRecord, mode: .videoRecording, options: [.allowBluetoothHFP, .defaultToSpeaker])
        try session.setActive(true)
    }

    private func refreshMicrophones() {
        let session = AVAudioSession.sharedInstance()
        microphones = (session.availableInputs ?? []).map { port in
            Microphone(id: port.uid, name: port.portName, kind: Self.kind(of: port.portType))
        }
        microphoneID = session.currentRoute.inputs.first?.uid ?? microphones.first?.id
    }

    private static func kind(of port: AVAudioSession.Port) -> Microphone.Kind {
        switch port {
        case .builtInMic: .builtIn
        case .headsetMic, .lineIn: .wired
        case .bluetoothHFP, .bluetoothLE: .bluetooth
        case .usbAudio: .usb
        default: .other
        }
    }

    /// A mic plugged in or unplugged: refresh the list and follow the route.
    private func watchRoute() {
        routeTask?.cancel()
        routeTask = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: AVAudioSession.routeChangeNotification) {
                guard let self else { return }
                self.refreshMicrophones()
                await self.engine.reconnectMicrophone()
            }
        }
    }

    /// Polls the input level ten times a second for the meter.
    private func startMetering() {
        meterTask?.cancel()
        meterTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if let decibels = await self.engine.audioLevel() {
                    self.level = Self.meterValue(decibels: decibels)
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    /// Maps -60 dB (silence) ... 0 dB (full scale) to 0 ... 1.
    nonisolated static func meterValue(decibels: Float) -> Double {
        let floor: Float = -60
        guard decibels > floor else { return 0 }
        return Double(min(1, (decibels - floor) / -floor))
    }

    // MARK: Sharpness hint

    private func apply(_ check: CaptureEngine.FrameCheck) {
        guard !isRecording else { return }
        let reading: SharpnessHint?
        if let smudge = check.smudge, smudge > Self.smudgeConfidence {
            reading = .smudged
        } else if let quality = check.faceQuality, quality < Self.softFaceQuality {
            reading = .soft
        } else if check.faceQuality == nil && check.smudge == nil {
            // Nothing to measure (no face in frame): keep what's shown.
            return
        } else {
            reading = nil
        }

        if let reading {
            goodReadings = 0
            lowReadings += 1
            if lowReadings >= Self.readingsToShow { hint = reading }
        } else {
            lowReadings = 0
            goodReadings += 1
            if goodReadings >= Self.readingsToHide { hint = nil }
        }
    }

    // MARK: Recording

    /// The record button and the capture buttons: stops a take, cancels a
    /// countdown, or counts down (if set) and starts a take. Starting keeps
    /// the take being reviewed.
    func primaryAction(countdown length: CountdownLength) async {
        if isRecording {
            await stopRecording()
        } else if countdown.isCounting {
            countdown.cancel()
        } else {
            reviewing = nil
            guard await countdown.run(length) else { return }
            // A firmer tap as the take starts, after the countdown's ticks.
            if length != .off { Haptics.impact(.heavy) }
            await startRecording()
        }
    }

    /// The take stays; back to the camera.
    func keep() {
        reviewing = nil
    }

    /// Deletes the take just recorded and records it again.
    func retake(countdown length: CountdownLength) async {
        guard let take = reviewing else { return }
        library.delete(take)
        reviewing = nil
        await primaryAction(countdown: length)
    }

    func startRecording() async {
        guard phase == .ready, !isRecording else { return }
        let url = URL.temporaryDirectory.appending(path: "take-\(UUID().uuidString).mov")
        isRecording = true
        recordingStartedAt = .now
        hint = nil
        await engine.startRecording(to: url)
    }

    func stopRecording() async {
        guard isRecording else { return }
        await engine.stopRecording()
        // `recordingFinished` saves the take when the file is closed.
    }

    private func recordingFinished(_ result: Result<URL, Error>) {
        isRecording = false
        recordingStartedAt = nil
        switch result {
        case .success(let url):
            Task {
                // Waits on screen for Keep, Check or Retake.
                reviewing = await save(movieAt: url, source: .recorded)
            }
        case .failure:
            Haptics.error()
            errorMessage = "That take didn't save. Check that your iPhone has free space, then try again."
        }
    }

    /// Saves a recorded or imported movie as a take for this room.
    @discardableResult
    func save(movieAt url: URL, source: FilmingTake.Source) async -> FilmingTake? {
        do {
            let duration = try await Self.duration(of: url)
            let take = try library.add(movieAt: url, to: roomID, duration: duration, source: source)
            Haptics.success()
            return take
        } catch {
            try? FileManager.default.removeItem(at: url)
            Haptics.error()
            errorMessage = "That take couldn't be saved. Try again."
            return nil
        }
    }

    /// The movie's real length, read from the file.
    nonisolated static func duration(of url: URL) async throws -> TimeInterval {
        let duration = try await AVURLAsset(url: url).load(.duration)
        return duration.seconds.isFinite ? duration.seconds : 0
    }

    private static func requestAccess(for media: AVMediaType) async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: media) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: media)
        default: false
        }
    }
}

extension FilmingModel {
    /// "2:14", or "1:02:05" for long takes.
    nonisolated static func formatted(duration: TimeInterval) -> String {
        Duration.seconds(duration.rounded()).formatted(.time(pattern: duration >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}
