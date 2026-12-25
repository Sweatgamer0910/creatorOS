//
//  SettingsScreens.swift
//  CreatorOS
//
//  Settings' own screens, each holding the explanation its row's footer
//  no longer carries:
//  - Notifications: due-date reminders, the time they come (9 AM unless
//    changed), and the next three as they'd be scheduled now.
//  - Break: pause reminders and the Producer's nudges for a while.
//  - About: the version, privacy policy, support and Diagnostics.
//

import SwiftUI

// MARK: - Notifications

struct NotificationsSettingsView: View {
    @AppStorage(Reminders.enabledKey) private var usesReminders = false
    @AppStorage(Reminders.timeKey) private var reminderMinutes = Reminders.Time.standard.minutes
    @State private var isChanging = false
    @State private var isShowingDenied = false
    @State private var upcoming: [Reminders.Plan] = []
    @State private var hasLoaded = false
    @Environment(\.creatorAPI) private var api
    @Environment(\.openURL) private var openURL
    private let reminders = Reminders.shared
    private let session = AuthSession.shared

    var body: some View {
        List {
            Section {
                Toggle("Due-Date Reminders", isOn: remindersBinding)
                    .disabled(isChanging)
                DatePicker("Time", selection: timeBinding, displayedComponents: .hourAndMinute)
                    .disabled(!usesReminders)
            } footer: {
                Text(footer)
            }
            Section {
                if upcoming.isEmpty {
                    Text(hasLoaded ? "No videos with a due date ahead." : "Loading…")
                        .foregroundStyle(Theme.Palette.textMuted)
                } else {
                    ForEach(upcoming, id: \.id) { plan in
                        ReminderPreviewRow(plan: plan)
                    }
                }
            } header: {
                Text("Next Reminders")
            } footer: {
                Text(usesReminders ? "Sent from this iPhone." : "These come once reminders are on.")
            }
            Section {
                Text("A reminder comes on the day a Pipeline video is due, at the time above. It's scheduled on this iPhone, so it works offline and nothing is sent to a server. A break pauses them; Settings › Break.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                if !session.isSignedIn {
                    Text("Until you sign in, reminders come from the videos on this iPhone.")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            } header: {
                Text("How Reminders Work")
            }
        }
        .scrollContentBackground(.hidden)
        .labelStyle(.quietIcon)
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await reminders.refreshAuthorization()
            await loadUpcoming()
        }
        .alert("Notifications are off", isPresented: $isShowingDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
            Button("Not Now", role: .cancel) {}
        } message: {
            Text("To get due-date reminders, allow notifications for CreatorOS in the Settings app.")
        }
    }

    private var footer: String {
        if usesReminders && reminders.authorization == .denied {
            return "Notifications are off for CreatorOS in the Settings app."
        }
        return "On the day a Pipeline video is due."
    }

    private func loadUpcoming() async {
        upcoming = await Reminders.upcoming(using: api)
        hasLoaded = true
    }

    /// The chosen time as a date today, for the picker.
    private var timeBinding: Binding<Date> {
        Binding(
            get: {
                let time = Reminders.Time(minutes: reminderMinutes)
                return Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = Reminders.Time(hour: parts.hour ?? Reminders.reminderHour, minute: parts.minute ?? 0).minutes
                Task {
                    await reminders.reschedule(using: api)
                    await loadUpcoming()
                }
            }
        )
    }

    /// Turning reminders on asks for permission the first time only (the
    /// app never asks at launch). If it was refused before, explain where
    /// to change it instead.
    private var remindersBinding: Binding<Bool> {
        Binding(
            get: { usesReminders },
            set: { newValue in
                isChanging = true
                Task {
                    if newValue {
                        switch await reminders.requestPermission() {
                        case .enabled:
                            usesReminders = true
                            await reminders.reschedule(using: api)
                        case .denied:
                            isShowingDenied = true
                        }
                    } else {
                        usesReminders = false
                        await reminders.removeAll()
                    }
                    isChanging = false
                }
            }
        )
    }
}

/// One reminder to come: what it says and when.
private struct ReminderPreviewRow: View {
    let plan: Reminders.Plan

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(plan.title)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
            if let date = plan.fireAt() {
                Text(date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day().hour().minute()))
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Break

struct BreakSettingsView: View {
    @State private var breakDays = BreakMode.defaultDays
    @Environment(\.creatorAPI) private var api
    private let breakMode = BreakMode.shared
    private let reminders = Reminders.shared

    var body: some View {
        List {
            Section {
                if let returnDay = breakMode.until {
                    LabeledContent("On a break until", value: BreakMode.label(for: BreakMode.lastDay(before: returnDay)))
                    Button("End Break") {
                        breakMode.end()
                        Task { await reminders.reschedule(using: api) }
                    }
                } else {
                    Picker("Length", selection: $breakDays) {
                        ForEach(BreakMode.dayOptions, id: \.self) { days in
                            Text(days == 1 ? "Today only" : "\(days) days").tag(days)
                        }
                    }
                    Button("Start Break") {
                        breakMode.start(days: breakDays)
                        Task { await reminders.reschedule(using: api) }
                    }
                }
            } footer: {
                Text(footer)
            }
            Section {
                Text("A break pauses due-date reminders and the Producer's nudges on Home. Nothing is deleted or moved, and everything picks up on the day you come back.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
            } header: {
                Text("What a Break Does")
            }
        }
        .scrollContentBackground(.hidden)
        .labelStyle(.quietIcon)
        .navigationTitle("Break")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var footer: String {
        if let returnDay = breakMode.until {
            return "Picks up on \(BreakMode.label(for: returnDay))."
        }
        return "Until \(BreakMode.label(for: BreakMode.returnDay(afterDays: breakDays, from: .now)))."
    }
}

// MARK: - About

struct AboutView: View {
    /// The website's privacy policy and the support address it lists.
    static let privacyURL = AppConfig.siteURL.appending(path: "privacy")
    static let supportURL = URL(string: "mailto:support.creatoros@gmail.com")!

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String
        return build.map { "\(short) (\($0))" } ?? short
    }

    var body: some View {
        List {
            Section {
                LabeledContent("Version", value: version)
            }
            Section {
                Link(destination: Self.privacyURL) {
                    Label("Privacy Policy", systemImage: "hand.raised")
                }
                Link(destination: Self.supportURL) {
                    Label("Contact Support", systemImage: "envelope")
                }
            }
            .foregroundStyle(Theme.Palette.text)
            Section {
                NavigationLink(value: SettingsRoute.diagnostics) {
                    Label("Diagnostics", systemImage: "stethoscope")
                }
            } footer: {
                Text("Kept on this iPhone unless you share a report.")
            }
        }
        .scrollContentBackground(.hidden)
        .labelStyle(.quietIcon)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Notifications") {
    NavigationStack { NotificationsSettingsView() }
        .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
        .preferredColorScheme(.dark)
}

#Preview("Break") {
    NavigationStack { BreakSettingsView() }
        .preferredColorScheme(.dark)
}

#Preview("About") {
    NavigationStack { AboutView() }
        .preferredColorScheme(.dark)
}
