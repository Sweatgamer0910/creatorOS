//
//  Reminders.swift
//  CreatorOS
//
//  Local notifications for pipeline due dates, on the day a video is due at
//  the creator's chosen time (9 AM unless they change it in Settings). The Producer decides which videos and how each reads
//  (ProducerSchedule): "Filming day: <title>", "Edit due today: <title>".
//  Local only: no push, no APNs, nothing that needs the paid developer
//  program.
//
//  Break mode (BreakMode) pauses them: nothing is scheduled for a day
//  inside a break, and reminders for later days stay put.
//
//  Permission is asked for only when the user turns reminders on in
//  Settings, never at launch. Tapping a reminder opens the video's room on
//  Home when it has one, otherwise the Pipeline tab.
//

import SwiftUI
import UserNotifications

@Observable
@MainActor
final class Reminders: NSObject {

    static let shared = Reminders()

    /// On/off, bound with @AppStorage in Settings. Off by default.
    static let enabledKey = "pipelineRemindersEnabled"
    /// Hour of the due date the reminder fires at by default, in the
    /// user's time zone.
    static let reminderHour = Time.standard.hour
    /// The chosen time, in minutes after midnight (Settings ›
    /// Notifications). 9 AM until changed.
    static let timeKey = "pipelineReminderMinutes"

    /// When on the due day reminders fire.
    nonisolated struct Time: Hashable, Sendable {
        var hour: Int
        var minute: Int

        /// 9 AM.
        static let standard = Time(hour: 9, minute: 0)

        init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }

        /// From minutes after midnight; anything out of range is 9 AM.
        init(minutes: Int) {
            guard (0..<(24 * 60)).contains(minutes) else { self = .standard; return }
            self.init(hour: minutes / 60, minute: minutes % 60)
        }

        var minutes: Int { hour * 60 + minute }
    }

    /// The time the creator chose, or 9 AM.
    static var time: Time {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: timeKey) != nil else { return .standard }
        return Time(minutes: defaults.integer(forKey: timeKey))
    }
    /// iOS keeps at most 64 pending local notifications per app; leave
    /// headroom for anything else the app schedules later.
    static let maxScheduled = 60

    /// Prefix for every request this service owns, so rescheduling never
    /// touches other notifications.
    nonisolated static let identifierPrefix = "pipeline-due-"
    nonisolated static let tabKey = "tab"
    nonisolated static let roomIDKey = "roomId"
    nonisolated static let roomTitleKey = "roomTitle"

    /// Set when the user taps a reminder; ContentView switches tabs and
    /// clears it.
    var requestedTab: AppTab?
    /// Set with `requestedTab = .home` when the tapped reminder's video has
    /// a room; Home opens it and clears it.
    var requestedRoom: StandupDestination?
    /// The latest known system permission, for the Settings footer.
    private(set) var authorization: UNAuthorizationStatus = .notDetermined

    private var center: UNUserNotificationCenter { .current() }

    var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: Self.enabledKey)
    }

    /// Call once at launch, before the first scene, so a tap that launches
    /// the app is delivered. This does not ask for permission.
    func install() {
        center.delegate = self
    }

    // MARK: Permission

    enum EnableResult {
        case enabled
        /// The user said no, now or earlier; only iPhone Settings can undo it.
        case denied
    }

    /// Asks for permission the first time; afterwards reports what the user
    /// already chose. Only called from the Settings toggle.
    func requestPermission() async -> EnableResult {
        await refreshAuthorization()
        if authorization == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            await refreshAuthorization()
        }
        return canSchedule ? .enabled : .denied
    }

    func refreshAuthorization() async {
        authorization = await center.notificationSettings().authorizationStatus
    }

    private var canSchedule: Bool {
        switch authorization {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }

    // MARK: Scheduling

    /// Replaces every pending pipeline reminder with one per item that's
    /// still due. Never asks for permission; does nothing without it.
    func reschedule(using api: any CreatorAPI) async {
        await refreshAuthorization()
        guard isEnabled, canSchedule else { return }
        guard let items = try? await api.listPipeline() else { return }
        // Rooms are optional: without them, reminders open the Pipeline.
        let rooms = (try? await api.listRooms()) ?? []
        await removeAll()
        for plan in Self.plans(for: items, rooms: rooms, pausedUntil: BreakMode.shared.until, at: Self.time) {
            try? await center.add(plan.request)
        }
    }

    /// The next few reminders as they'd be scheduled now, for Settings'
    /// preview. Shown whether or not reminders are on.
    static func upcoming(using api: any CreatorAPI, limit: Int = 3) async -> [Plan] {
        guard let items = try? await api.listPipeline() else { return [] }
        let rooms = (try? await api.listRooms()) ?? []
        return Array(plans(for: items, rooms: rooms, pausedUntil: BreakMode.shared.until, at: time).prefix(limit))
    }

    func removeAll() async {
        let ids = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// One planned reminder. Pure data, so the date logic can be checked
    /// without the notification center.
    struct Plan: Equatable {
        let id: String
        let title: String
        let body: String
        let fireDate: DateComponents
        /// The video's room, when it has one.
        var roomID: VideoRoom.ID?
        var roomTitle: String?

        /// When it fires, as a date (for the preview).
        func fireAt(calendar: Calendar = .current) -> Date? {
            calendar.date(from: fireDate)
        }

        var request: UNNotificationRequest {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            if let roomID {
                content.userInfo = [
                    Reminders.tabKey: AppTab.home.rawValue,
                    Reminders.roomIDKey: roomID,
                    Reminders.roomTitleKey: roomTitle ?? "",
                ]
            } else {
                content.userInfo = [Reminders.tabKey: AppTab.pipeline.rawValue]
            }
            return UNNotificationRequest(
                identifier: id,
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: fireDate, repeats: false)
            )
        }
    }

    /// The Producer's due videos (unpublished, with a due date) whose
    /// reminder time hasn't passed, soonest first. The due date is read as a calendar day
    /// in the user's time zone. Nothing fires before `pausedUntil` (the end
    /// of a break).
    static func plans(
        for items: [ContentItem],
        rooms: [VideoRoom] = [],
        pausedUntil: Date? = nil,
        at time: Time = .standard,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [Plan] {
        ProducerSchedule.dated(items)
            .compactMap { item, due -> Plan? in
                var components = calendar.dateComponents([.year, .month, .day], from: due)
                components.hour = time.hour
                components.minute = time.minute
                guard let fireAt = calendar.date(from: components), fireAt > now else { return nil }
                if let pausedUntil, fireAt < pausedUntil { return nil }
                let room = ProducerStandup.room(for: item, in: rooms)
                return Plan(
                    id: identifierPrefix + item.id,
                    title: ProducerSchedule.reminderTitle(for: item),
                    body: ProducerSchedule.reminderBody(for: item, hasRoom: room != nil),
                    fireDate: components,
                    roomID: room?.id,
                    roomTitle: room?.title
                )
            }
            .prefix(maxScheduled)
            .map(\.self)
    }
}

// MARK: - Delivery and taps

extension Reminders: UNUserNotificationCenterDelegate {
    /// Show the banner even when CreatorOS is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let info = response.notification.request.content.userInfo
        guard let raw = info[Self.tabKey] as? String else { return }
        let roomID = info[Self.roomIDKey] as? String
        let roomTitle = info[Self.roomTitleKey] as? String ?? ""
        await MainActor.run {
            if let roomID {
                requestedRoom = .room(id: roomID, title: roomTitle)
            }
            requestedTab = AppTab(rawValue: raw)
        }
    }
}
