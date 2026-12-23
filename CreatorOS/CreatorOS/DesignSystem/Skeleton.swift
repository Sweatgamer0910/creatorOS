//
//  Skeleton.swift
//  CreatorOS
//
//  Loading, designed (DESIGN.md rule 9): the screen's real layout, filled
//  with `SkeletonData`, redacted. It appears only after 200 ms and only
//  when nothing is cached, so a fast or cached load shows nothing at all
//  and never flashes. It holds still (no shimmer, no pulse), so Reduce
//  Motion needs nothing extra; it fades in, which is already a cross-fade.
//  VoiceOver hears "Loading" once, as one element.
//
//      case .loading:
//          IdeaSkeletonRows().skeleton(cachedIn: .idea)
//

import SwiftUI

extension View {
    /// Shows this view, redacted, as the loading state, once the load has
    /// run past `Theme.Motion.skeletonDelay`. If the local store already
    /// holds any of `kinds`, the load is a quick read, so nothing shows.
    /// Pass no kinds for data that's never cached (channel numbers).
    func skeleton(cachedIn kinds: RecordKind..., label: String = "Loading") -> some View {
        modifier(Skeleton(kinds: kinds, label: label))
    }
}

/// When a skeleton shows. Pure, so it's tested without a view.
enum SkeletonPolicy {
    /// Nothing cached and the load has outlasted the delay.
    static func shows(isCached: Bool, elapsed: Duration) -> Bool {
        !isCached && elapsed >= Theme.Motion.skeletonDelay
    }

    /// True when the store holds anything of these kinds.
    @MainActor
    static func isCached(_ kinds: [RecordKind], in store: LocalStore?) -> Bool {
        guard let store else { return false }
        return kinds.contains { store.hasPulled($0) || !store.records($0).isEmpty }
    }
}

private struct Skeleton: ViewModifier {
    let kinds: [RecordKind]
    let label: String

    @Environment(\.localStore) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShowing = false

    func body(content: Content) -> some View {
        content
            .redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .opacity(isShowing ? 1 : 0)
            // One element, read once: the placeholder text is never heard.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityHidden(!isShowing)
            .task {
                guard !SkeletonPolicy.isCached(kinds, in: store) else { return }
                try? await Task.sleep(for: Theme.Motion.skeletonDelay)
                guard !Task.isCancelled else { return }
                withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
                    isShowing = true
                }
            }
    }
}

// MARK: - Placeholder data

/// Neutral stand-ins for the skeleton layouts. Redaction draws them as
/// bars, and VoiceOver never reads them. Never a digit, a real-looking
/// title or a name, in case one ever shows unredacted.
enum SkeletonData {
    static let shortLine = "Placeholder line"
    static let line = "A placeholder line of text here"
    static let longLine = "A longer placeholder line of text that wraps"

    static let ideas: [Idea] = (0..<6).map { index in
        Idea(
            id: "skeleton-idea-\(index)",
            title: index.isMultiple(of: 2) ? line : longLine,
            notes: index.isMultiple(of: 3) ? line : nil,
            createdAt: .distantPast,
            updatedAt: .distantPast
        )
    }

    static let scripts: [Script] = (0..<5).map { index in
        Script(
            id: "skeleton-script-\(index)",
            title: index.isMultiple(of: 2) ? line : longLine,
            hook: "", intro: "", body: "", outro: "",
            hookComplete: false, introComplete: false, bodyComplete: false, outroComplete: false,
            ideaId: nil,
            updatedAt: .distantPast
        )
    }

    /// Cards without due dates or links, so nothing on them is a fact.
    static func cards(in status: PipelineStatus, count: Int) -> [ContentItem] {
        (0..<count).map { index in
            ContentItem(id: "skeleton-card-\(status.rawValue)-\(index)", title: index.isMultiple(of: 2) ? line : shortLine, status: status)
        }
    }

    /// No trend data, so no chart is drawn; the badge redacts to a bar.
    static let insights: [CoachInsight] = (0..<3).map { index in
        CoachInsight(
            id: "skeleton-insight-\(index)",
            type: .pattern,
            confidence: .medium,
            message: index.isMultiple(of: 2) ? longLine : line
        )
    }

    static let memory: [ChannelMemoryEntry] = MemoryCategory.allCases.prefix(3).enumerated().map { index, category in
        ChannelMemoryEntry(
            id: "skeleton-memory-\(index)",
            category: category,
            text: index.isMultiple(of: 2) ? longLine : line,
            source: .you,
            createdAt: .distantPast
        )
    }
}

/// A card of placeholder lines in the shape of a real card: a heading and
/// a few lines. For cards whose real content can't be stood in for safely
/// (charts, scores), so no chart or ring is ever drawn from made-up data.
struct SkeletonCard: View {
    var lines = 3

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(SkeletonData.shortLine)
                .font(Theme.Font.section)
            ForEach(0..<lines, id: \.self) { index in
                Text(index == lines - 1 ? SkeletonData.line : SkeletonData.longLine)
                    .font(Theme.Font.body)
            }
        }
        .foregroundStyle(Theme.Palette.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

#Preview("Skeleton card") {
    VStack(spacing: Theme.Space.base) {
        SkeletonCard()
        SkeletonCard(lines: 2)
    }
    .skeleton()
    .padding(Theme.Space.base)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}

/// Placeholder rows inside a List, as one row: the real row view repeated
/// with separators. One list row means one "Loading" for VoiceOver.
struct SkeletonRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    @ViewBuilder let row: (Item) -> Row

    init(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.row = row
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            ForEach(items) { item in
                row(item)
                if item.id != items.last?.id {
                    Divider()
                }
            }
        }
        .padding(.vertical, Theme.Space.xs)
    }
}
