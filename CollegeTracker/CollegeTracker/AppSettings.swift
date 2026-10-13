//
//  AppSettings.swift
//  CollegeTracker
//
//  @AppStorage keys for the Settings screen, plus the haptics helper that
//  respects the "Confetti & haptics" switch.
//

import SwiftUI
import UIKit

enum AppSettingsKey {
    /// "Confetti & haptics" — celebration effects on the grade reveal and
    /// a light tap when a score is saved. On by default.
    static let celebrations = "celebrationsEnabled"
    /// "Remind me before exams". Off until the person turns it on, since it
    /// needs notification permission.
    static let remindersEnabled = "remindersEnabled"
    /// How many days before an assessment the reminder fires (0 = same day).
    static let reminderLeadDays = "reminderLeadDays"
}

enum Haptics {
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: AppSettingsKey.celebrations) as? Bool ?? true
    }

    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func tap() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
