//
//  OnboardingPage.swift
//  CreatorOS
//
//  One page style for the first run and the Channel Memory interview: a
//  large question or title, one line under it, the page's own content,
//  and its actions pinned to the bottom, above the keyboard. No symbols,
//  no feature lists: the content is the product itself.
//

import SwiftUI

struct OnboardingPage<Content: View, Actions: View>: View {
    let title: String
    var message: String?
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    header
                    content
                    // At accessibility sizes the actions scroll with the
                    // page, so they never crowd out the question.
                    if typeSize.isAccessibilitySize {
                        actionStack
                    }
                }
                .padding(Theme.Space.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            if !typeSize.isAccessibilitySize {
                actionStack
                    .padding(.horizontal, Theme.Space.lg)
                    .padding(.vertical, Theme.Space.base)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(title)
                .font(Theme.Font.display)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var actionStack: some View {
        VStack(spacing: Theme.Space.sm) {
            actions
        }
    }
}

/// The creator's own words being typed: New York, on the background, with
/// a hairline. Used for the first idea and the interview's answers.
struct WritingField: View {
    let placeholder: String
    @Binding var text: String
    var lines: ClosedRange<Int> = 1...4
    var focus: FocusState<Bool>.Binding

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .font(Theme.Font.writing)
            .foregroundStyle(Theme.Palette.text)
            .lineLimit(lines)
            .focused(focus)
            .padding(Theme.Space.md)
            .frame(minHeight: Theme.Size.minTapTarget)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.Palette.surface))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.md)
                    .stroke(Theme.Palette.border, lineWidth: Theme.Stroke.hairline)
            )
    }
}

/// A line under a button saying exactly what choosing it means.
struct ChoiceCaption: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(Theme.Font.caption)
            .foregroundStyle(Theme.Palette.textMuted)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.bottom, Theme.Space.sm)
    }
}

/// A failure under the field: what happened, in place, with no shake.
struct InlineError: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.circle")
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.danger)
            .fixedSize(horizontal: false, vertical: true)
            .transition(.opacity)
            .onAppear { AccessibilityNotification.Announcement(message).post() }
    }
}

#Preview("Onboarding page") {
    @Previewable @State var text = ""
    @Previewable @FocusState var isFocused: Bool
    OnboardingPage(title: "What's your next video about?", message: "A working title is plenty.") {
        WritingField(placeholder: "A working title or a rough idea", text: $text, focus: $isFocused)
    } actions: {
        Button {} label: { Text("Continue").frame(maxWidth: .infinity) }
            .buttonStyle(.creatorPrimary)
        ChoiceCaption("Saved to Idea Lab on this iPhone.")
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
