//
//  ScrollingTitle.swift
//  CreatorOS
//
//  A navigation title that names the thing once its header scrolls under
//  the bar: "Script" becomes the script's title, "Video Room" the video's.
//  While the header is in view it already shows the name, so the bar
//  keeps the short, generic one.
//
//      ScrollView { VStack { Header().scrollingTitleHeader() … } }
//          .scrollingNavigationTitle("Script", title: draft.title)
//
//  Global frames, not scroll geometry, so it works the same on iOS 17.
//

import SwiftUI

extension View {
    /// On the ScrollView. Shows `base` until the view marked with
    /// `scrollingTitleHeader()` has scrolled fully under the bar, then
    /// `title` (or `base` again if `title` is blank).
    func scrollingNavigationTitle(_ base: String, title: String) -> some View {
        modifier(ScrollingNavigationTitle(base: base, title: title))
    }

    /// Marks the header whose scrolling away switches the title.
    func scrollingTitleHeader() -> some View {
        modifier(ScrollingTitleHeader())
    }
}

/// What the header needs from the screen: where the bar ends, and where
/// to say it has gone under it.
struct ScrollingTitleLink {
    let barBottom: CGFloat
    let isHeaderAway: Binding<Bool>
}

extension EnvironmentValues {
    @Entry var scrollingTitleLink: ScrollingTitleLink?
}

private struct ScrollingNavigationTitle: ViewModifier {
    let base: String
    let title: String

    @State private var barBottom: CGFloat = 0
    @State private var isHeaderAway = false

    private var shown: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return isHeaderAway && !trimmed.isEmpty ? trimmed : base
    }

    func body(content: Content) -> some View {
        content
            // The top of the visible content: the scroll view's top plus
            // the bar sitting over it (content scrolls under the bars).
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.frame(in: .global).minY + proxy.safeAreaInsets.top
            } action: { bottom in
                barBottom = bottom
            }
            .environment(\.scrollingTitleLink, ScrollingTitleLink(barBottom: barBottom, isHeaderAway: $isHeaderAway))
            .navigationTitle(shown)
    }
}

private struct ScrollingTitleHeader: ViewModifier {
    @Environment(\.scrollingTitleLink) private var link

    func body(content: Content) -> some View {
        if let link {
            content.onGeometryChange(for: Bool.self) { proxy in
                proxy.frame(in: .global).maxY < link.barBottom
            } action: { isAway in
                link.isHeaderAway.wrappedValue = isAway
            }
        } else {
            content
        }
    }
}

#Preview("Scrolling title") {
    NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.base) {
                Text(SampleData.scripts[0].title)
                    .font(Theme.Font.h1)
                    .foregroundStyle(Theme.Palette.text)
                    .scrollingTitleHeader()
                ForEach(0..<30) { line in
                    Text("Line \(line + 1)")
                        .font(Theme.Font.writing)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .scrollingNavigationTitle("Script", title: SampleData.scripts[0].title)
        .navigationBarTitleDisplayMode(.inline)
    }
    .preferredColorScheme(.dark)
}
