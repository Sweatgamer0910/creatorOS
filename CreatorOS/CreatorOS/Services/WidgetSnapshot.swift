//
//  WidgetSnapshot.swift
//  CreatorOS
//
//  What the home screen widget shows: the next video due and the health
//  score. The app writes it to the App Group container whenever it
//  refreshes (WidgetSync.swift); the widget only reads it. Widgets can't
//  sign in or call the API themselves.
//
//  Built into both targets: CreatorOS and CreatorOSWidgetExtension.
//

import Foundation

nonisolated struct WidgetSnapshot: Codable, Hashable, Sendable {
    struct NextVideo: Codable, Hashable, Sendable {
        let title: String
        let stage: PipelineStatus
        let dueDate: Date
    }

    /// nil when nothing unpublished has a due date.
    var nextVideo: NextVideo?
    /// nil when the score couldn't be loaded.
    var health: HealthScore?
    /// True while the app runs on MockCreatorAPI, so the widget can say so.
    var isSampleData: Bool
    var updatedAt: Date

    /// The unpublished item due soonest; overdue items come first.
    static func nextVideo(in pipeline: [ContentItem]) -> NextVideo? {
        pipeline
            .compactMap { item -> NextVideo? in
                guard item.status != .published, let due = item.dueDate else { return nil }
                return NextVideo(title: item.title, stage: item.status, dueDate: due)
            }
            .min { $0.dueDate < $1.dueDate }
    }

    /// Same content, ignoring when it was written.
    func hasSameContent(as other: WidgetSnapshot) -> Bool {
        nextVideo == other.nextVideo && health == other.health && isSampleData == other.isSampleData
    }
}

nonisolated enum WidgetSnapshotStore {
    static var fileURL: URL? {
        AppGroup.containerURL?.appending(path: "widget-snapshot.json")
    }

    /// False on builds without the App Group (see AppGroup.swift).
    static var isAvailable: Bool { fileURL != nil }

    static func read() -> WidgetSnapshot? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    static func write(_ snapshot: WidgetSnapshot) throws {
        guard let fileURL else { return }
        try encoder.encode(snapshot).write(to: fileURL, options: .atomic)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
