//
//  SettingsView.swift
//  CollegeTracker
//
//  Settings — profile card, look & feel, grading & reminders, your data.
//  Sketch: PopSettings.dc.html.
//

import SwiftUI
import SwiftData
import UIKit
import UserNotifications

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var semesters: [Semester]
    @Query private var profiles: [UserProfile]

    @State private var showingResetConfirm = false
    @State private var showingReseedConfirm = false
    @State private var showingProfile = false
    @State private var notificationsBlocked = false
    /// Flipping this back to false sends the app to the welcome flow again.
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage(AppSettingsKey.celebrations) private var celebrations = true
    @AppStorage(AppSettingsKey.remindersEnabled) private var remindersEnabled = false
    @AppStorage(AppSettingsKey.reminderLeadDays) private var reminderLeadDays = 1

    private var profile: UserProfile? { profiles.first }

    private var courseCount: Int { semesters.flatMap(\.courses).count }
    private var entryCount: Int {
        semesters.flatMap(\.courses).flatMap(\.elements).flatMap(\.entries).count
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    PopScreenHeader(title: "Settings")
                    profileCard
                    lookAndFeel
                    gradingAndReminders
                    yourData
                    Text("College Tracker · Version \(appVersion) · Everything stays on your phone")
                        .popText(.caption)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .background(Theme.paper.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0)
                    .background(Theme.paper.ignoresSafeArea(edges: .top))
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: SettingsPage.self) { page in
                switch page {
                case .gradeScale: GradeScaleView()
                }
            }
            .sheet(isPresented: $showingProfile) {
                if let profile { ProfileView(profile: profile) }
            }
            .confirmationDialog("Load sample data?",
                                isPresented: $showingReseedConfirm,
                                titleVisibility: .visible) {
                Button("Replace with sample data", role: .destructive) {
                    MockDataSeeder.seed(context: context)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes all your current semesters, courses and grades and replaces them with sample data.")
            }
            .confirmationDialog("Clear all data?",
                                isPresented: $showingResetConfirm,
                                titleVisibility: .visible) {
                Button("Clear everything", role: .destructive) {
                    try? context.delete(model: GradeEntry.self)
                    try? context.delete(model: GradeElement.self)
                    try? context.delete(model: Course.self)
                    try? context.delete(model: Semester.self)
                    try? context.save()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("All semesters, courses and grades will be permanently deleted. Your profile stays.")
            }
            .task { _ = UserProfile.current(in: context) }
            .task(id: scenePhase) { await refreshNotificationState() }
        }
        .tint(Theme.grape)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    // MARK: - Profile card

    private var profileCard: some View {
        Button { showingProfile = true } label: {
            HStack(spacing: 14) {
                PopAvatar(profile: profile, size: 56, fill: Theme.tangerine)
                VStack(alignment: .leading, spacing: 1) {
                    Text(profile?.hasName == true ? profile!.name : "Add your name")
                        .font(PopFont.make(size: 18, weight: .heavy))
                        .lineLimit(1)
                    Text(profile.map { $0.subtitle.isEmpty ? "Tap to fill in your profile" : $0.subtitle } ?? "")
                        .font(PopTextStyle.meta.font)
                        .lineLimit(1)
                }
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                if let year = profile?.yearOfStudy {
                    Text(year)
                        .font(PopFont.make(size: 12, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.white))
                        .fixedSize()
                }
            }
            .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.lemon))
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Edit your profile")
    }

    // MARK: - Look & feel

    private var lookAndFeel: some View {
        VStack(alignment: .leading, spacing: 8) {
            PopSectionLabel(title: "Look & feel")
            PopCard {
                VStack(alignment: .leading, spacing: 0) {
                    Toggle(isOn: $celebrations) {
                        settingLabel("Confetti & haptics",
                                     caption: "Grade reveal when a letter grade is saved, and haptics")
                    }
                    .toggleStyle(.pop)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
        }
    }

    // MARK: - Grading & reminders

    private var gradingAndReminders: some View {
        VStack(alignment: .leading, spacing: 8) {
            PopSectionLabel(title: "Grading & reminders")
            PopCard {
                VStack(alignment: .leading, spacing: 0) {
                    NavigationLink(value: SettingsPage.gradeScale) {
                        HStack {
                            settingLabel("İztech 4.0 grade scale")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundStyle(Theme.muted)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    divider

                    Toggle(isOn: Binding(get: { remindersEnabled }, set: setReminders)) {
                        settingLabel("Remind me before exams",
                                     caption: notificationsBlocked
                                        ? "Notifications are off for this app in iOS Settings"
                                        : "A notification at 09:00 for each dated item")
                    }
                    .toggleStyle(.pop)

                    if notificationsBlocked {
                        Button("Open iOS Settings") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(PopFont.make(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.grape)
                        .frame(minHeight: 44)
                    }

                    if remindersEnabled {
                        divider
                        HStack {
                            settingLabel("Remind me")
                            Spacer()
                            Menu {
                                Picker("Remind me", selection: $reminderLeadDays) {
                                    Text("On the day").tag(0)
                                    Text("1 day before").tag(1)
                                    Text("2 days before").tag(2)
                                    Text("3 days before").tag(3)
                                    Text("1 week before").tag(7)
                                }
                            } label: {
                                Text(leadLabel)
                                    .font(PopFont.make(size: 14, weight: .heavy))
                                    .foregroundStyle(Theme.ink)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Theme.lemon))
                                    .frame(minHeight: 44)
                            }
                            .accessibilityLabel("Remind me \(leadLabel)")
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
        }
    }

    private var leadLabel: String {
        switch reminderLeadDays {
        case 0:  return "On the day"
        case 1:  return "1 day before"
        case 7:  return "1 week before"
        default: return "\(reminderLeadDays) days before"
        }
    }

    private func setReminders(_ on: Bool) {
        guard on else { remindersEnabled = false; return }
        Task {
            let allowed = await ExamReminders.requestPermission()
            remindersEnabled = allowed
            notificationsBlocked = !allowed
        }
    }

    /// Picks up a permission change made in iOS Settings while we were away.
    private func refreshNotificationState() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        notificationsBlocked = status == .denied
        if status == .denied { remindersEnabled = false }
    }

    // MARK: - Your data

    private var yourData: some View {
        VStack(alignment: .leading, spacing: 8) {
            PopSectionLabel(title: "Your data")
            PopCard {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(semesters.count) semesters · \(courseCount) courses · \(entryCount) entries")
                        .popText(.caption)
                        .padding(.vertical, 8)
                    divider
                    dataRow("Load sample data", systemImage: "arrow.clockwise") { showingReseedConfirm = true }
                    divider
                    dataRow("Replay welcome", systemImage: "sparkles") { hasCompletedOnboarding = false }
                    divider
                    dataRow("Clear all data", systemImage: "trash", destructive: true) { showingResetConfirm = true }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
        }
    }

    private func dataRow(_ title: String, systemImage: String, destructive: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(PopFont.make(size: 15, weight: .heavy))
                    .foregroundStyle(destructive ? Theme.danger : Theme.ink)
                Spacer()
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(destructive ? Theme.danger : Theme.muted)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Pieces

    private func settingLabel(_ title: String, caption: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(PopFont.make(size: 15, weight: .heavy)).foregroundStyle(Theme.ink)
            if let caption { Text(caption).popText(.caption) }
        }
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(height: 1)
    }
}

enum SettingsPage: Hashable {
    case gradeScale
}

// MARK: - Grade scale

/// The İztech letter-grade table, as the old Settings card showed it.
struct GradeScaleView: View {
    private let grades: [(LetterGrade, String)] = [
        (.aa, "90 – 100"), (.ba, "85 – 89"),
        (.bb, "75 – 84"), (.cb, "65 – 74"),
        (.cc, "60 – 64"), (.dc, "55 – 59"),
        (.dd, "50 – 54"), (.fd, "40 – 49"),
        (.ff, "0 – 39"),  (.na, "Absent"),
        (.s,  "Pass/Fail")
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Grade scale").popText(.screenTitle)
                Text("İztech 4.0 scale. S counts as passed but adds no GPA points.")
                    .popText(.caption)
                PopCard {
                    VStack(spacing: 0) {
                        ForEach(Array(grades.enumerated()), id: \.offset) { i, pair in
                            let (grade, range) = pair
                            HStack(spacing: 12) {
                                PopGradeBadge(grade: grade, fill: Theme.letterColor(grade),
                                              foreground: Theme.textOn(Theme.letterColor(grade)),
                                              size: 38)
                                Text(range).font(PopTextStyle.body.font).foregroundStyle(Theme.muted)
                                Spacer()
                                Text(grade.isPassFail ? "–" : grade.points.gpaString)
                                    .font(PopFont.make(size: 17, weight: .heavy))
                                    .foregroundStyle(Theme.ink)
                                    .monospacedDigit()
                            }
                            .padding(.vertical, 8)
                            .accessibilityElement(children: .combine)
                            if i < grades.count - 1 {
                                Rectangle().fill(Theme.hairline).frame(height: 1)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
        }
        .background(Theme.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}
