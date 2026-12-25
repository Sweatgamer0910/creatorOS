//
//  Studio.swift
//  CreatorOS
//
//  Studio pieces (DESIGN.md): `studioGlass`, the only way to put custom
//  glass on a control; `studioSheet` and `studioBottomBar`, which let the
//  system's sheets and bars do the work; and `RowGroup`, one surface
//  holding several rows with hairline separators, so screens don't stack
//  a card per item.
//

import SwiftUI

// MARK: - Glass

/// Which glass a control floats on.
enum StudioGlassStyle {
    /// Everywhere glass is allowed: the Writer bar, teleprompter controls
    /// and the room's next-step bar.
    case regular
    /// Over the live camera only, so the picture stays visible.
    case clear
}

extension View {
    /// Liquid Glass behind a control on iOS 26 and later. On iOS 17 and 18,
    /// and under Reduce Transparency, a solid `surfaceRaised` with a
    /// hairline border instead.
    ///
    /// Only for the four places DESIGN.md allows (the Writer bar, the
    /// teleprompter and filming controls, the room's next-step bar). Never
    /// on cards, charts, rows, badges or text. Put neighboring glass
    /// controls in one `GlassEffectContainer`.
    func studioGlass<S: InsettableShape>(
        _ style: StudioGlassStyle = .regular,
        in shape: S,
        interactive: Bool = false
    ) -> some View {
        modifier(StudioGlass(style: style, shape: shape, interactive: interactive))
    }
}

private struct StudioGlass<S: InsettableShape>: ViewModifier {
    let style: StudioGlassStyle
    let shape: S
    let interactive: Bool

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.studioSolidGlass) private var forcesSolid

    func body(content: Content) -> some View {
        if #available(iOS 26, *), !reduceTransparency, !forcesSolid {
            if style == .clear {
                // Clear glass needs a dimming layer beneath it so content
                // stays legible over a bright picture.
                content
                    .glassEffect(glass, in: shape)
                    .background(shape.fill(Color.black.opacity(Theme.Filming.clearGlassDim)))
            } else {
                content.glassEffect(glass, in: shape)
            }
        } else {
            content
                .background(shape.fill(Theme.Palette.surfaceRaised))
                .overlay(shape.strokeBorder(Theme.Palette.border, lineWidth: Theme.Stroke.hairline))
        }
    }

    @available(iOS 26, *)
    private var glass: Glass {
        let base: Glass = style == .clear ? .clear : .regular
        return base.interactive(interactive)
    }
}

/// Neighboring glass controls, rendered together so they can blend and
/// morph (`GlassEffectContainer` on iOS 26; a plain stack before).
struct StudioGlassContainer<Content: View>: View {
    var spacing: CGFloat = Theme.Filming.glassSpacing
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

extension EnvironmentValues {
    /// Shows every `studioGlass` as its solid Reduce Transparency fallback.
    /// The system setting can't be set from a preview; this lets previews
    /// and tests look at that state.
    @Entry var studioSolidGlass = false
}

// MARK: - Sheets

/// How much of the screen a sheet's task needs.
enum StudioSheetFit {
    /// A quick choice or a short read: half height, can grow to full.
    case half
    /// Writing, editing or reading at length: full height.
    case full

    var detents: Set<PresentationDetent> {
        switch self {
        case .half: [.medium, .large]
        case .full: [.large]
        }
    }
}

extension View {
    /// Every sheet's presentation: detents that fit the task, a visible drag
    /// indicator, and the system's sheet background (Liquid Glass on iOS 26),
    /// so put no background of your own on the sheet's content. At
    /// accessibility text sizes a sheet always opens full height.
    func studioSheet(_ fit: StudioSheetFit) -> some View {
        modifier(StudioSheet(fit: fit))
    }
}

private struct StudioSheet: ViewModifier {
    let fit: StudioSheetFit
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let sized = content
            .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : fit.detents)
            .presentationDragIndicator(.visible)
        if #available(iOS 26, *) {
            sized
        } else {
            // Before Liquid Glass, the app's own background, as it was.
            sized.presentationBackground(Theme.Palette.background)
        }
    }
}

// MARK: - Bottom bars

extension View {
    /// A custom bar along the bottom (a footnote, a Restore button). On
    /// iOS 26 it's a `safeAreaBar`, so content scrolling under it gets the
    /// system's scroll edge effect and stays readable; before that, a
    /// `safeAreaInset` on the app's background.
    func studioBottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        modifier(StudioBottomBar(bar: bar()))
    }
}

private struct StudioBottomBar<Bar: View>: ViewModifier {
    let bar: Bar

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.safeAreaBar(edge: .bottom) { bar }
        } else {
            content.safeAreaInset(edge: .bottom) {
                bar.background(Theme.Palette.background)
            }
        }
    }
}

// MARK: - Row group

/// One surface holding rows, with hairline separators between them (the
/// Settings pattern). Use it instead of a card per item.
///
///     RowGroup(ideas) { idea in IdeaRow(idea: idea) }
struct RowGroup<Data: RandomAccessCollection, ID: Hashable, Row: View>: View {
    let data: Data
    let id: KeyPath<Data.Element, ID>
    @ViewBuilder let row: (Data.Element) -> Row

    init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder row: @escaping (Data.Element) -> Row) {
        self.data = data
        self.id = id
        self.row = row
    }

    var body: some View {
        let firstID = data.first?[keyPath: id]
        VStack(alignment: .leading, spacing: 0) {
            ForEach(data, id: id) { element in
                if element[keyPath: id] != firstID {
                    RowSeparator()
                }
                row(element)
                    .padding(.horizontal, Theme.Space.base)
                    .padding(.vertical, Theme.Space.md)
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.minTapTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
        }
        .cardSurface(padding: 0)
    }
}

extension RowGroup where Data.Element: Identifiable, ID == Data.Element.ID {
    init(_ data: Data, @ViewBuilder row: @escaping (Data.Element) -> Row) {
        self.init(data, id: \.id, row: row)
    }
}

/// The hairline between rows, inset to line up with the rows' text.
private struct RowSeparator: View {
    var body: some View {
        Rectangle()
            .fill(Theme.Palette.border)
            .frame(height: Theme.Stroke.hairline)
            .padding(.leading, Theme.Space.base)
            .accessibilityHidden(true)
    }
}

#Preview("Glass and rows") {
    VStack(alignment: .leading, spacing: Theme.Space.lg) {
        SectionHeader("Scripts")
        RowGroup(SampleData.scripts) { script in
            Text(script.title)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
        }
        HStack(spacing: Theme.Space.sm) {
            Label("Tighten", systemImage: "scissors")
                .padding(Theme.Space.md)
                .studioGlass(in: Capsule(), interactive: true)
            Label("Record", systemImage: "record.circle")
                .padding(Theme.Space.md)
                .studioGlass(.clear, in: Capsule())
        }
        .foregroundStyle(Theme.Palette.text)
    }
    .padding(Theme.Space.base)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
