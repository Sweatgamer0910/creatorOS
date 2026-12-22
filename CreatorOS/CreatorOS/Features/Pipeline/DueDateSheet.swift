//
//  DueDateSheet.swift
//  CreatorOS
//
//  Set, change or remove a video's due date. One sheet for every place a
//  date can be changed: a pipeline card, the Video Room header and Home.
//  A calendar, three quick choices, and Remove Date. If reminders are off,
//  it offers them once, inline; permission is asked only if the creator
//  taps that offer.
//

import SwiftUI

/// The video whose date is being changed.
struct DueDateTarget: Identifiable, Hashable {
    let itemID: ContentItem.ID
    let title: String
    let current: Date?

    var id: ContentItem.ID { itemID }

    init(_ item: ContentItem) {
        itemID = item.id
        title = item.title
        current = item.dueDate
    }
}

extension View {
    /// Presents DueDateSheet for `target` and saves through DueDateChange
    /// (which reschedules reminders and refreshes the widget).
    func dueDateSheet(item target: Binding<DueDateTarget?>, onSaved: @escaping (ContentItem) -> Void = { _ in }) -> some View {
        modifier(DueDateSheetPresenter(target: target, onSaved: onSaved))
    }
}

private struct DueDateSheetPresenter: ViewModifier {
    @Binding var target: DueDateTarget?
    let onSaved: (ContentItem) -> Void
    @Environment(\.creatorAPI) private var api

    func body(content: Content) -> some View {
        content.sheet(item: $target) { target in
            DueDateSheet(title: target.title, current: target.current) { day in
                let saved = try await DueDateChange.apply(day: day, to: target.itemID, api: api)
                onSaved(saved)
            }
        }
    }
}

struct DueDateSheet: View {
    let title: String
    let current: Date?
    /// Saves the chosen day, or nil to remove the date. Throws so the
    /// sheet can say what went wrong and stay open.
    let onSave: (Date?) async throws -> Void

    @State private var day: Date
    @State private var isSaving = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(title: String, current: Date?, onSave: @escaping (Date?) async throws -> Void) {
        self.title = title
        self.current = current
        self.onSave = onSave
        _day = State(initialValue: current ?? DueDate.QuickChoice.tomorrow.day())
    }

    /// Nothing to save if the same day is still chosen.
    private var isUnchanged: Bool {
        current.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false
    }

    var body: some View {
        NavigationStack {
            Form {
                // Quick choices first, so they're in view at the medium
                // detent; the calendar is for any other day.
                Section {
                    QuickChoices(day: $day)
                } header: {
                    Text(title)
                }
                Section {
                    DatePicker("Due date", selection: $day, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                }
                if current != nil {
                    Section {
                        Button("Remove Date", role: .destructive) { save(nil) }
                            .disabled(isSaving)
                            .accessibilityHint("The video stays on the Pipeline without a date")
                    }
                }
                ReminderOffer()
                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.danger)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle(current == nil ? "Set Due Date" : "Change Due Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                            .accessibilityLabel("Saving")
                    } else {
                        Button("Save") { save(day) }
                            .disabled(isUnchanged)
                    }
                }
            }
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
    }

    private func save(_ day: Date?) {
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await onSave(day)
                dismiss()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription ?? "The date didn't save. Try again."
                Haptics.error()
            }
            isSaving = false
        }
    }
}

/// Tomorrow, This Weekend, Next Week: one row each, with the day it
/// means, and a check on the one chosen.
private struct QuickChoices: View {
    @Binding var day: Date

    var body: some View {
        ForEach(DueDate.QuickChoice.allCases) { choice in
            let choiceDay = choice.day()
            let isChosen = Calendar.current.isDate(day, inSameDayAs: choiceDay)
            Button {
                day = choiceDay
            } label: {
                HStack(spacing: Theme.Space.sm) {
                    Text(choice.title)
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.text)
                    Spacer(minLength: Theme.Space.sm)
                    Text(choiceDay.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                    Image(systemName: "checkmark")
                        .font(Theme.Font.caption.weight(.semibold))
                        .foregroundStyle(Theme.Palette.accent)
                        .opacity(isChosen ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: Theme.Size.minTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(choice.title), \(choiceDay.formatted(date: .complete, time: .omitted))")
            .accessibilityAddTraits(isChosen ? .isSelected : [])
        }
    }
}

/// Shown once ever, and only while reminders are off. Asks for
/// notification permission only when tapped.
private struct ReminderOffer: View {
    private enum Phase { case hidden, offered, on, denied }

    @AppStorage(Reminders.enabledKey) private var usesReminders = false
    @AppStorage("dueDateReminderOfferShown") private var wasOffered = false
    @State private var state: Phase?
    @Environment(\.creatorAPI) private var api

    var body: some View {
        Group {
            switch state ?? .hidden {
            case .hidden:
                EmptyView()
            case .offered:
                Section {
                    Text("Get a reminder at 9 AM on the day it's due.")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.text)
                    Button("Turn On Reminders") { turnOn() }
                    Button("Not Now") { state = .hidden }
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            case .on:
                Section {
                    Label("Reminders are on. Change them in Settings.", systemImage: "bell")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            case .denied:
                Section {
                    Text("Notifications are off for CreatorOS. Turn them on in iPhone Settings › Notifications.")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            }
        }
        .onAppear {
            // Decided once per sheet, so the offer doesn't vanish the
            // moment it's recorded as shown.
            guard state == nil else { return }
            if !usesReminders && !wasOffered {
                state = .offered
                wasOffered = true
            } else {
                state = .hidden
            }
        }
    }

    private func turnOn() {
        Task {
            switch await Reminders.shared.requestPermission() {
            case .enabled:
                usesReminders = true
                state = .on
                await Reminders.shared.reschedule(using: api)
            case .denied:
                state = .denied
            }
        }
    }
}

#Preview("Set a date") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            DueDateSheet(title: SampleData.pipeline[0].title, current: nil) { _ in }
        }
        .preferredColorScheme(.dark)
}

/// The sheet's content without the presentation, so text-size and
/// contrast variants apply to it.
#Preview("Sheet content") {
    DueDateSheet(title: SampleData.pipeline[0].title, current: SampleData.pipeline[0].dueDate) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Change a date") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            DueDateSheet(title: SampleData.pipeline[0].title, current: SampleData.pipeline[0].dueDate) { _ in }
        }
        .preferredColorScheme(.dark)
}
