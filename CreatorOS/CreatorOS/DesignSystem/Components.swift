//
//  Components.swift
//  CreatorOS
//
//  Reusable building blocks for native screens. Mirrors the web app's
//  Card (flat/glass), primary/secondary buttons, eyebrow labels, empty
//  states and the Fact / Pattern / Recommendation / Hypothesis insight
//  badge that every AI-ish claim in CreatorOS must carry.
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

/// Amber, high-emphasis. One per screen region.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.onAccent)
            .padding(.vertical, Theme.Space.md)
            .padding(.horizontal, Theme.Space.lg)
            .frame(minHeight: Theme.Size.minTapTarget)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .fill(Theme.Palette.accent)
            )
            .modifier(PressFeedback(isPressed: configuration.isPressed, dims: true))
    }
}

/// Quiet, bordered. For everything that isn't the main action.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.text)
            .padding(.vertical, Theme.Space.md)
            .padding(.horizontal, Theme.Space.lg)
            .frame(minHeight: Theme.Size.minTapTarget)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .fill(Theme.Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .strokeBorder(Theme.Palette.border, lineWidth: 1)
            )
            .modifier(PressFeedback(isPressed: configuration.isPressed, dims: false))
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

// MARK: - Eyebrow

/// Small mono, tracked, amber label above a heading ("STAGE 01 — IDEA").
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
struct InsightBadge: View {
    let kind: InsightKind
    let confidence: InsightConfidence

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Two short lines rather than letters split across lines.
                VStack(alignment: .leading, spacing: 0) {
                    Text(kind.label)
                    Text(confidence.label).foregroundStyle(Theme.Palette.textMuted)
                }
            } else {
                HStack(spacing: Theme.Space.xs) {
                    Text(kind.label)
                    Text("·").foregroundStyle(Theme.Palette.textMuted)
                    Text(confidence.label)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
                // A label is never squeezed: neighbors wrap around it.
                .fixedSize()
            }
        }
        .font(Theme.Font.eyebrow)
        .foregroundStyle(kind.tint)
        .padding(.horizontal, Theme.Space.sm)
        .padding(.vertical, Theme.Space.xs)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.sm).fill(kind.tint.opacity(Theme.Tint.labelFill))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(kind.label), \(confidence.label) confidence")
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
                .foregroundStyle(Theme.Palette.accent)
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
            Eyebrow(text: "Stage 01 — Idea")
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
