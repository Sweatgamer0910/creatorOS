//
//  Components.swift
//  CreatorOS
//
//  Reusable building blocks for native screens: the card surface, the
//  three button styles (primary, secondary, quiet), section headers, empty
//  states and the Fact / Pattern / Recommendation / Hypothesis insight
//  badge that every AI-ish claim in CreatorOS must carry.
//  Shared with the widget extension (which still uses `Eyebrow`).
//

import SwiftUI

// MARK: - Card surface

/// The web Card's "flat" surface: a very subtle top-to-bottom gradient,
/// a hairline border, and an inset top highlight (light catching the edge).
struct CardSurface: ViewModifier {
    var padding: CGFloat = Theme.Space.base
    var radius: CGFloat = Theme.Radius.lg

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.Palette.surfaceRaised, Theme.Palette.surface],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.Palette.border, lineWidth: 1)
            )
            .overlay(alignment: .top) {
                // Inset top highlight.
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.06), .clear],
                            startPoint: .top,
                            endPoint: .center
                        ),
                        lineWidth: 1
                    )
            }
    }
}

extension View {
    func cardSurface(padding: CGFloat = Theme.Space.base, radius: CGFloat = Theme.Radius.lg) -> some View {
        modifier(CardSurface(padding: padding, radius: radius))
    }
}

// MARK: - Buttons

/// Amber, high-emphasis. One per screen region. Disabled, it loses its
/// amber entirely: a dimmed amber still reads as "do this".
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.h3)
            .foregroundStyle(isEnabled ? Theme.Palette.onAccent : Theme.Palette.textMuted)
            .padding(.vertical, Theme.Space.md)
            .padding(.horizontal, Theme.Space.lg)
            .frame(minHeight: Theme.Size.minTapTarget)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .fill(isEnabled ? Theme.Palette.accent : Theme.Palette.surfaceRaised)
            )
            .modifier(PressFeedback(isPressed: configuration.isPressed, dims: true))
    }
}

/// Bordered. For everything that isn't the main action. Disabled, the
/// label fades and the border stays, so the button's place is kept.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.h3)
            .foregroundStyle(isEnabled ? Theme.Palette.text : Theme.Palette.textMuted.opacity(Theme.Emphasis.disabled))
            .padding(.vertical, Theme.Space.md)
            .padding(.horizontal, Theme.Space.lg)
            .frame(minHeight: Theme.Size.minTapTarget)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .fill(Theme.Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .strokeBorder(Theme.Palette.border, lineWidth: Theme.Stroke.hairline)
            )
            .modifier(PressFeedback(isPressed: configuration.isPressed, dims: false))
    }
}

/// Text only: Dismiss, Not Now, Skip. Still a full 44 pt target.
/// Disabled, the text fades further.
struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.textMuted.opacity(isEnabled ? 1 : Theme.Emphasis.disabledQuiet))
            .padding(.horizontal, Theme.Space.sm)
            .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            .contentShape(Rectangle())
            .modifier(PressFeedback(isPressed: configuration.isPressed, dims: true))
    }
}

/// A press gives under the finger. With Reduce Motion it doesn't shrink;
/// it only dims, so the press still shows.
private struct PressFeedback: ViewModifier {
    let isPressed: Bool
    let dims: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed && !reduceMotion ? Theme.Motion.pressedScale : 1)
            .opacity(isPressed && (dims || reduceMotion) ? Theme.Motion.pressedOpacity : 1)
            .animation(.snappy(duration: Theme.Motion.fast), value: isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var creatorPrimary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var creatorSecondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == QuietButtonStyle {
    static var creatorQuiet: QuietButtonStyle { QuietButtonStyle() }
}

// MARK: - Section header

/// A section's title: headline weight, `text` color, title case. With an
/// optional quiet action at the trailing edge ("See All", "Edit").
struct SectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    init(_ title: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // At accessibility sizes the action goes under the title, so
        // neither is squeezed into a sliver.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Space.sm))
        layout {
            Text(title)
                .font(Theme.Font.section)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.creatorQuiet)
                    .fixedSize()
                    // "Edit Shot List", not a bare "Edit".
                    .accessibilityLabel("\(actionTitle) \(title)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Eyebrow (widget only)

/// Small mono, tracked, amber label. Retired from app screens (use
/// `SectionHeader`); kept for the home screen widget, where it still fits.
struct Eyebrow: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(Theme.Font.eyebrow)
            .tracking(1.5)
            .foregroundStyle(Theme.Palette.accent)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Insight badge (non-negotiable product rule)

/// Every AI or rule-based insight is labeled with what kind of claim it is
/// and how confident the system is. Never show an insight without this.
/// Quiet on purpose: muted text and a small symbol per kind, no box and no
/// brand color, so the label informs without competing with the insight.
/// `textMuted` keeps at least 5:1 contrast on every surface.
struct InsightBadge: View {
    let kind: InsightKind
    let confidence: InsightConfidence

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Two short lines rather than words split across lines.
                VStack(alignment: .leading, spacing: 0) {
                    Label(kind.label, systemImage: kind.systemImage)
                    Text("\(confidence.label) confidence")
                }
            } else {
                Label {
                    Text("\(kind.label) · \(confidence.label) confidence")
                } icon: {
                    Image(systemName: kind.systemImage)
                }
                // A label is never squeezed: neighbors wrap around it.
                .fixedSize()
            }
        }
        .labelStyle(BadgeLabelStyle())
        .font(Theme.Font.muted)
        .foregroundStyle(Theme.Palette.textMuted)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.label), \(confidence.label) confidence")
    }
}

/// Symbol and text close together, aligned on the text's baseline.
private struct BadgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
            configuration.icon.accessibilityHidden(true)
            configuration.title
        }
    }
}

extension InsightKind {
    /// A small symbol per kind, so the kind reads at a glance without color.
    var systemImage: String {
        switch self {
        case .fact: "checkmark.circle"
        case .pattern: "chart.line.uptrend.xyaxis"
        case .recommendation: "arrow.forward.circle"
        case .hypothesis: "questionmark.circle"
        }
    }
}

// MARK: - Empty state

/// The web app's rule: empty states teach, they never look broken.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Theme.Space.md) {
            Image(systemName: systemImage)
                .font(.system(.largeTitle))
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.text)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.creatorPrimary)
                    .padding(.top, Theme.Space.sm)
            }
        }
        .padding(Theme.Space.xl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Inline error

/// A refresh that failed while content is still showing (offline, server
/// trouble): a calm line above the content with a way to try again. What
/// was already loaded stays on screen; nothing goes blank.
struct InlineErrorBanner: View {
    let message: String
    let onRetry: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Space.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Space.md))
        layout {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                Image(systemName: "exclamationmark.icloud")
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
                Text(message)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Retry", action: onRetry)
                .buttonStyle(.creatorSecondary)
        }
        .cardSurface(padding: Theme.Space.md)
        .accessibilityElement(children: .contain)
    }
}

#Preview("Components") {
    ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            SectionHeader("Stage 01: Idea", actionTitle: "See All") {}
            Text("Every video starts as one object.")
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.text)
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                InsightBadge(kind: .pattern, confidence: .medium)
                Text("Uploads roughly every 6 days")
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
            }
            .cardSurface()
            HStack {
                Button("Sign up") {}.buttonStyle(.creatorPrimary)
                Button("Log in") {}.buttonStyle(.creatorSecondary)
                Button("Dismiss") {}.buttonStyle(.creatorQuiet)
            }
            EmptyStateView(
                systemImage: "lightbulb",
                title: "No ideas yet",
                message: "Capture the next video before it slips away.",
                actionTitle: "New idea",
                action: {}
            )
            InlineErrorBanner(message: "You're offline. Check your connection and try again.") {}
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}

// MARK: - Adaptive row

/// A row that becomes a column at accessibility text sizes, so an icon,
/// badge or count beside text never squeezes that text into a sliver (or
/// breaks words mid-letter). Use it wherever two things sit side by side
/// and either can grow with Dynamic Type.
struct AdaptiveHStack<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = Theme.Space.sm
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}
