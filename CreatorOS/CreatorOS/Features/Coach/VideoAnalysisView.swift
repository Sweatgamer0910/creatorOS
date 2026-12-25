//
//  VideoAnalysisView.swift
//  CreatorOS
//
//  One published video with the Analyst (DESIGN.md rule 6): the hero, the
//  first-7-days comparison in words with two bars on one scale, likes and
//  comments as rows, the captures chart with scrubbing, lessons one at a
//  time, and two links onward. The method sits behind one row. No scores,
//  ratios or percentages, and the chart only draws YouTube's real captures.
//

import SwiftUI

struct VideoAnalysisView: View {
    let video: PublishedVideo
    let all: [PublishedVideo]

    @Environment(\.creatorAPI) private var api
    @Environment(\.teamEngine) private var engine
    @State private var model: VideoAnalysisModel?

    var body: some View {
        Group {
            if let model {
                VideoAnalysisContent(model: model)
            } else {
                Theme.Palette.background.ignoresSafeArea()
            }
        }
        .navigationTitle("Analyst")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if model == nil {
                model = VideoAnalysisModel(video: video, all: all, api: api, engine: engine)
            }
            await model?.loadRoom()
        }
    }
}

private struct VideoAnalysisContent: View {
    @Bindable var model: VideoAnalysisModel
    @State private var editing: AnalystLesson?
    @State private var openRoom: VideoRoom?
    @State private var isStartingIdea = false
    @State private var isShowingMethod = false
    @AppStorage(FeatureFlags.askAboutThisKey) private var asksAboutThis = false
    @Environment(\.creatorAPI) private var api

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                VideoHero(video: model.video)
                ComparisonSection(model: model)
                VideoCapturesSection(video: model.video)
                LessonPager(model: model, onEdit: { editing = $0 })
                // Labs, off by default.
                if asksAboutThis {
                    AskSection(
                        subject: .video(model.video, all: model.allVideos),
                        isSampleData: isDeviceOnly(api)
                    )
                }
                VideoLinksSection(
                    room: model.room,
                    onOpenRoom: { openRoom = $0 },
                    onStartIdea: { isStartingIdea = true },
                    onShowMethod: { isShowingMethod = true }
                )
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .tabDestination(item: $openRoom) { room in
            RoomScreen(destination: .room(id: room.id, title: room.title))
        }
        .sheet(item: $editing) { lesson in
            ProposalEditorSheet(
                navigationTitle: "Edit Lesson",
                footer: "Saving keeps it in Channel Memory under Lessons, where the team can read it.",
                text: model.memoryText(for: lesson),
                acceptTitle: "Save",
                lines: 3...10
            ) { try await model.save(lesson, editedText: $0) }
        }
        .sheet(isPresented: $isStartingIdea) {
            QuickIdeaSheet(
                onSave: { await model.saveIdea($0) },
                failureMessage: { model.errorMessage.take() },
                placeholder: "What's the next video?",
                footer: "Saved to Idea Lab, with a note that it started from \"\(model.video.title)\"."
            )
        }
        .sheet(isPresented: $isShowingMethod) {
            VideoMethodSheet(video: model.video)
        }
        .alert("Couldn't save", isPresented: isShowingError, presenting: model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }

    /// Errors from the idea sheet show inside it, not as an alert behind it.
    private var isShowingError: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil && !isStartingIdea },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

private extension Optional {
    /// Reads the value once and clears it.
    mutating func take() -> Wrapped? {
        defer { self = nil }
        return self
    }
}

// MARK: - Previews

/// Previews only: videos for the designed states.
private enum VideoAnalysisPreviewData {
    /// A room linked to v11's Pipeline card, so the room link shows.
    static let api = MockCreatorAPI(
        latency: .zero,
        rooms: SampleData.rooms + [VideoRoom(
            id: "room-v11", title: "The $0 thumbnail workflow", stage: .published,
            ideaID: nil, scriptID: nil, contentItemID: "c6",
            brief: "", titleOptions: [], shotList: [], createdAt: .now, updatedAt: .now
        )]
    )

    private static func capture(_ days: Int, from start: Date, views: Int, hidden: Bool) -> VideoCapture {
        VideoCapture(
            capturedAt: Calendar.current.date(byAdding: .day, value: days, to: start) ?? start,
            viewCount: views,
            likeCount: hidden ? nil : views / 25,
            commentCount: hidden ? nil : views / 120
        )
    }

    /// Ten days old, likes and comments turned off.
    static let hiddenLikes: PublishedVideo = {
        let start = Calendar.current.date(byAdding: .day, value: -10, to: .now) ?? .now
        return PublishedVideo(
            id: "hidden", title: "Why I stopped using a teleprompter", publishedAt: start,
            captures: (1...10).map { capture($0, from: start, views: 900 * $0, hidden: true) }
        )
    }()

    /// Fourteen days old with no capture between day 4 and day 12.
    static let noDaySeven: PublishedVideo = {
        let start = Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .now
        return PublishedVideo(
            id: "gap", title: "One lens for a whole year", publishedAt: start,
            captures: [1, 2, 3, 4, 12, 13].map { capture($0, from: start, views: 700 * $0, hidden: false) }
        )
    }()
}

private func analysisPreview(_ video: PublishedVideo, engine: any TeamEngine = MockTeamEngine(wordDelay: .zero)) -> some View {
    NavigationStack {
        VideoAnalysisView(video: video, all: SampleData.publishedVideos.filter { $0.id != video.id } + [video])
    }
    .environment(\.creatorAPI, VideoAnalysisPreviewData.api)
    .environment(\.teamEngine, engine)
    .preferredColorScheme(.dark)
}

#Preview("Loaded") {
    analysisPreview(SampleData.publishedVideos[1])
}

#Preview("Too new, no Apple Intelligence") {
    analysisPreview(SampleData.publishedVideos[0], engine: UnavailableTeamEngine(availability: .appleIntelligenceOff))
}

#Preview("Hidden likes") {
    analysisPreview(VideoAnalysisPreviewData.hiddenLikes)
}

#Preview("No day-7 capture") {
    analysisPreview(VideoAnalysisPreviewData.noDaySeven)
}

#Preview("AX5") {
    analysisPreview(SampleData.publishedVideos[1])
        .dynamicTypeSize(.accessibility5)
}
