//
//  TakeTranscriber.swift
//  CreatorOS
//
//  Turns a take's audio into timed words with Apple's on-device speech
//  model (SpeechTranscriber, iOS 26). The audio never leaves the iPhone.
//  The first check may download the speech model for the user's language
//  from Apple, once, the way Siri and Dictation do.
//

import AVFoundation
import Foundation
import Speech

nonisolated enum TakeTranscriberError: LocalizedError {
    case noAudio
    case unsupportedLanguage

    var errorDescription: String? {
        switch self {
        case .noAudio: "This take has no sound to check."
        case .unsupportedLanguage: "On-device transcription doesn't support your iPhone's language yet."
        }
    }
}

@available(iOS 26.0, *)
nonisolated enum TakeTranscriber {

    enum Availability: Sendable {
        case ready(Locale)
        /// This iPhone can't run the speech model.
        case unsupportedDevice
        /// The model doesn't cover the user's language.
        case unsupportedLanguage
    }

    static func availability() async -> Availability {
        guard SpeechTranscriber.isAvailable else { return .unsupportedDevice }
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: .current) else {
            return .unsupportedLanguage
        }
        return .ready(locale)
    }

    enum Stage: Sendable {
        case preparingModel
        case readingAudio
        case transcribing(Double)
    }

    /// Every word in the take with its time. `onStage` is called as work
    /// moves along (from a background task).
    static func transcribe(
        movieAt movieURL: URL,
        locale: Locale,
        onStage: @escaping @Sendable (Stage) -> Void
    ) async throws -> [TimedWord] {
        let transcriber = SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [],
            attributeOptions: [.audioTimeRange]
        )

        onStage(.preparingModel)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }

        onStage(.readingAudio)
        let asset = AVURLAsset(url: movieURL)
        guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else { throw TakeTranscriberError.noAudio }
        let duration = try await asset.load(.duration).seconds
        let audioURL = URL.temporaryDirectory.appending(path: "takecheck-\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: audioURL) }
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw TakeTranscriberError.noAudio
        }
        try await export.export(to: audioURL, as: .m4a)
        let file = try AVAudioFile(forReading: audioURL)

        onStage(.transcribing(0))
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        // Results stream in while the analyzer reads the file; the stream
        // ends once the file is finished.
        async let collected = collectWords(from: transcriber, duration: duration, onStage: onStage)
        try await analyzer.start(inputAudioFile: file, finishAfterFile: true)
        return try await collected
    }

    private static func collectWords(
        from transcriber: SpeechTranscriber,
        duration: TimeInterval,
        onStage: @escaping @Sendable (Stage) -> Void
    ) async throws -> [TimedWord] {
        var words: [TimedWord] = []
        for try await result in transcriber.results {
            words += timedWords(in: result.text)
            if duration > 0 {
                onStage(.transcribing(min(1, result.range.end.seconds / duration)))
            }
        }
        return words.sorted { $0.start < $1.start }
    }

    /// Each run of the result carries its time range. A run with more than
    /// one word shares its time evenly between them.
    private static func timedWords(in text: AttributedString) -> [TimedWord] {
        var words: [TimedWord] = []
        for run in text.runs {
            guard let range = run.audioTimeRange else { continue }
            let pieces = String(text[run.range].characters).split(whereSeparator: \.isWhitespace)
            guard !pieces.isEmpty else { continue }
            let start = range.start.seconds
            let step = range.duration.seconds / Double(pieces.count)
            for (index, piece) in pieces.enumerated() {
                words.append(TimedWord(
                    text: String(piece),
                    start: start + step * Double(index),
                    end: start + step * Double(index + 1)
                ))
            }
        }
        return words
    }
}
