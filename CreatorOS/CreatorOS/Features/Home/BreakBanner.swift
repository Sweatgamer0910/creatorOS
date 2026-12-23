//
//  BreakBanner.swift
//  CreatorOS
//
//  A quiet line at the top of Home while the creator is on a break, and
//  HomeNotice, the one-line shape it shares with the week-after question
//  and sync errors.
//

import SwiftUI

struct BreakBanner: View {
    let returnDay: Date
    let onEnd: () -> Void

    var body: some View {
        HomeNotice(systemImage: "moon.zzz") {
            Text("On a break until \(BreakMode.label(for: BreakMode.lastDay(before: returnDay)))")
                .accessibilityHint("Reminders and nudges pick up on \(BreakMode.label(for: returnDay))")
        } actions: {
            Button("End", action: onEnd)
                .buttonStyle(.creatorQuiet)
                .fixedSize()
                .accessibilityLabel("End the break")
        }
    }
}

/// One quiet line above Today: a symbol, the words, and a small action.
/// Not a card, so it sits straight on the background.
struct HomeNotice<Message: View, Actions: View>: View {
    let systemImage: String
    @ViewBuilder let message: Message
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.sm) {
            Image(systemName: systemImage)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            message
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            actions
        }
        .frame(minHeight: Theme.Size.minTapTarget)
    }
}

#Preview("Break banner") {
    VStack {
        BreakBanner(returnDay: BreakMode.returnDay(afterDays: 7, from: .now)) {}
        Spacer()
    }
    .padding(Theme.Space.base)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
