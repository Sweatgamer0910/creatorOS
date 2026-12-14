//
//  BreakBanner.swift
//  CreatorOS
//
//  A quiet line at the top of Home while the creator is on a break. It
//  says when things pick up again and nothing else.
//

import SwiftUI

struct BreakBanner: View {
    let returnDay: Date
    let onEnd: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            Image(systemName: "moon.zzz")
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("On a break until \(BreakMode.label(for: BreakMode.lastDay(before: returnDay)))")
                    .font(Theme.Font.body.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Reminders and nudges pick up on \(BreakMode.label(for: returnDay)).")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button("End", action: onEnd)
                .font(Theme.Font.caption.weight(.medium))
                .foregroundStyle(Theme.Palette.textMuted)
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                .accessibilityLabel("End the break")
        }
        .padding(.horizontal, Theme.Space.base)
        .padding(.vertical, Theme.Space.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.lg).fill(Theme.Palette.surface))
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
