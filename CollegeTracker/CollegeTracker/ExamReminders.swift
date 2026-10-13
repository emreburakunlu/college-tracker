//
//  ExamReminders.swift
//  CollegeTracker
//
//  "Remind me before exams": one local notification per upcoming, ungraded
//  assessment, at 09:00 the chosen number of days before it is due.
//
//  The whole set is rebuilt whenever the inputs change (MainTabView watches
//  the upcoming items and the two settings), so there is no per-entry
//  bookkeeping: remove every pending reminder of ours, add the current ones.
//

import Foundation
import SwiftData
import UserNotifications

enum ExamReminders {

    private static let idPrefix = "exam-reminder-"
    /// iOS keeps at most 64 pending requests per app; leave some headroom.
    private static let maxPending = 60
    private static let hour = 9

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: AppSettingsKey.remindersEnabled)
    }

    static var leadDays: Int {
        UserDefaults.standard.object(forKey: AppSettingsKey.reminderLeadDays) as? Int ?? 1
    }

    /// Asks for permission. Returns whether notifications may be shown.
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    /// Replaces every pending reminder with the ones `items` call for (or
    /// with none when the setting is off).
    static func reschedule(_ items: [AssessmentItem]) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(idPrefix) }
        )
        guard isEnabled else { return }

        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional else { return }

        let cal = Calendar.current
        let now = Date.now
        var added = 0
        for item in items {
            guard added < maxPending, let due = item.entry.dueDate else { continue }
            let day = cal.date(byAdding: .day, value: -leadDays, to: cal.startOfDay(for: due)) ?? due
            guard let fire = cal.date(bySettingHour: hour, minute: 0, second: 0, of: day),
                  fire > now else { continue }

            let content = UNMutableNotificationContent()
            content.title = "\(item.element.label(for: item.entry)) · \(item.course.displayCode)"
            content.body = body(daysBefore: leadDays, due: due)
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(
                dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire),
                repeats: false
            )
            let id = idPrefix + String(added)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            added += 1
        }
    }

    private static func body(daysBefore: Int, due: Date) -> String {
        switch daysBefore {
        case 0:  return "It's today. Good luck!"
        case 1:  return "It's tomorrow, \(due.formatted(.dateTime.weekday(.wide)))."
        default: return "It's in \(daysBefore) days, on \(due.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))."
        }
    }
}
