//
//  VideoAnalysisModel.swift
//  CreatorOS
//
//  One published video, read by the Analyst: YouTube's counts as of their
//  capture date, the same-age comparison with earlier videos (simple math,
//  done by code), and up to three lessons the creator can keep in Channel
//  Memory.
//

import Foundation

@Observable
@MainActor
final class VideoAnalysisModel {

    enum LessonState: Equatable {
        case proposed
        case saved
        case dismissed
    }

    let video: PublishedVideo
    let comparisons: [MetricComparison]
    private(set) var lessons: [AnalystLesson] = []
    private(set) var states: [AnalystLesson.ID: LessonState] = [:]
    /// The lesson being written, while the Analyst works.
    private(set) var streaming: String?
    private(set) var failure: String?
    var errorMessage: String?

    private let all: [PublishedVideo]
    private let api: any CreatorAPI
    private let engine: any TeamEngine
    private var task: Task<Void, Never>?

    init(video: PublishedVideo, all: [PublishedVideo], api: any CreatorAPI, engine: any TeamEngine) {
        self.video = video
        self.all = all
        self.api = api
        self.engine = engine
        comparisons = VideoComparison.comparisons(for: video, among: all)
    }

    var availability: TeamAvailability { engine.availability }
    var usesSampleAnswers: Bool { engine.usesSampleAnswers }
    var isWriting: Bool { streaming != nil }

    /// YouTube's captures, oldest first. Only real captures; nothing
    /// between them is filled in.
    var history: [VideoCapture] {
        video.captures.sorted { $0.capturedAt < $1.capturedAt }
    }

    /// Lessons need something to learn from: the same-age comparison.
    var canWriteLessons: Bool { comparisons.contains { $0.average != nil } }

    /// Too new for the comparison: when it'll be ready.
    var comparisonDate: Date? {
        comparisons.isEmpty ? VideoComparison.windowDate(for: video) : nil
    }

    func state(of lesson: AnalystLesson) -> LessonState {
        states[lesson.id] ?? .proposed
    }

    // MARK: Lessons

    /// Asks for one to three new lessons. Earlier proposals that weren't
    /// kept are replaced.
    func askForLessons() {
        guard !isWriting else { return }
        task?.cancel()
        failure = nil
        lessons.removeAll { state(of: $0) != .saved }
        streaming = ""
        task = Task {
            defer { streaming = nil }
            do {
                let memory = (try? await api.listMemory()) ?? []
                let context = AnalystContext.make(for: video, among: all, memory: memory)
                for try await event in engine.analyze(AnalystRequest(context: context)) {
                    switch event {
                    case .partial(let text):
                        streaming = text
                    case .completed(let lesson):
                        lessons.append(lesson)
                        streaming = ""
                    }
                }
            } catch is CancellationError {
            } catch {
                failure = ChannelMemoryModel.message(for: error)
            }
        }
    }

    /// What a lesson says in Channel Memory: which video it came from, so
    /// it still makes sense when read later.
    func memoryText(for lesson: AnalystLesson) -> String {
        "From \"\(video.title)\": \(lesson.memoryText)"
    }

    /// Keeps a lesson in Channel Memory, as written or as edited.
    func save(_ lesson: AnalystLesson, editedText: String? = nil) async throws {
        let text = editedText.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? memoryText(for: lesson)
        do {
            _ = try await api.createMemoryEntry(NewMemoryEntry(
                category: .lesson, text: text, source: .teammate(.analyst)
            ))
            states[lesson.id] = .saved
            Haptics.success()
        } catch {
            Haptics.error()
            throw error
        }
    }

    func dismiss(_ lesson: AnalystLesson) {
        states[lesson.id] = .dismissed
    }
}
