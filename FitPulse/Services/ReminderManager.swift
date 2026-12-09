//
//  ReminderManager.swift
//  FitPulse
//
//  Schedules local workout reminder notifications at the user's preferred
//  time and days. Notifications are per-account (keyed by UID) so each
//  account can have its own schedule. Uses UNUserNotificationCenter.
//

import Foundation
import Observation
import UserNotifications

struct ReminderSettings: Codable {
    var isEnabled: Bool = false
    var hour: Int = 7
    var minute: Int = 0
    /// Weekday components: 1=Sunday, 2=Monday, … 7=Saturday
    var weekdays: [Int] = [2, 3, 4, 5, 6] // Mon–Fri default
}

@Observable
final class ReminderManager: NSObject {

    private(set) var settings: ReminderSettings = ReminderSettings()
    private(set) var permissionStatus: UNAuthorizationStatus = .notDetermined
    private var uid: String?

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
        Task { await refreshPermissionStatus() }
    }

    // MARK: - Load / Switch Account

    func load(uid: String) {
        self.uid = uid
        let key = settingsKey(uid: uid)
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(ReminderSettings.self, from: data) {
            settings = decoded
        } else {
            settings = ReminderSettings()
        }
    }

    func reset() {
        uid = nil
        settings = ReminderSettings()
    }

    // MARK: - Permissions

    func requestPermission() async {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            permissionStatus = granted ? .authorized : .denied
            if granted && settings.isEnabled { scheduleNotifications() }
        } catch {
            print("🔔 Notification permission error: \(error)")
        }
    }

    func refreshPermissionStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permissionStatus = settings.authorizationStatus
    }

    // MARK: - Settings

    func updateSettings(_ newSettings: ReminderSettings) {
        settings = newSettings
        saveSettings()
        cancelNotifications()
        if settings.isEnabled && permissionStatus == .authorized {
            scheduleNotifications()
        }
    }

    // MARK: - Scheduling

    private func scheduleNotifications() {
        guard let uid else { return }
        let center = UNUserNotificationCenter.current()

        let content = UNMutableNotificationContent()
        content.title = "Time to Work Out! 💪"
        content.body = "Your fitness goal is waiting. Open FitPulse and get moving!"
        content.sound = .default

        for weekday in settings.weekdays {
            var comps = DateComponents()
            comps.weekday = weekday
            comps.hour = settings.hour
            comps.minute = settings.minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let identifier = "workout-reminder-\(uid)-\(weekday)"
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            center.add(request)
        }
    }

    private func cancelNotifications() {
        guard let uid else { return }
        let identifiers = (1...7).map { "workout-reminder-\(uid)-\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func cancelAll() {
        guard let uid else { return }
        let identifiers = (1...7).map { "workout-reminder-\(uid)-\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    // MARK: - Persistence

    private func settingsKey(uid: String) -> String { "reminderSettings-\(uid)" }

    private func saveSettings() {
        guard let uid else { return }
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey(uid: uid))
        }
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension ReminderManager: UNUserNotificationCenterDelegate {
    /// Show notification even when app is in foreground.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
