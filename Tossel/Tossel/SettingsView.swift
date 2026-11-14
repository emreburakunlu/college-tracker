//
//  SettingsView.swift
//  Tossel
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
                    Text("Tossel · Version \(appVersion) · Everything stays on your phone")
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

    private var gradeScaleCaption: String {
        let scale = GradeScaleStore.shared.scale
        let name = scale.matchingPreset?.name ?? "Custom"
        return "\(name) · top GPA \(scale.maxPoints.gpaString)"
    }


    private var gradingAndReminders: some View {
        VStack(alignment: .leading, spacing: 8) {
            PopSectionLabel(title: "Grading & reminders")
            PopCard {
                VStack(alignment: .leading, spacing: 0) {
                    NavigationLink(value: SettingsPage.gradeScale) {
                        HStack {
                            settingLabel("Grade scale", caption: gradeScaleCaption)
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

/// Pick the scale your university uses, or edit any letter. The GPA
/// everywhere updates as soon as something here changes.
struct GradeScaleView: View {
    @Bindable private var store = GradeScaleStore.shared
    @Query private var courses: [Course]
    @State private var pendingPreset: GradeScale?

    private var currentName: String { store.scale.matchingPreset?.name ?? "Custom" }

    /// Letters saved on courses that the scale doesn't have.
    private var lettersOffScale: [String] {
        let raws = courses.compactMap(\.letterGradeRaw)
        return Array(Set(raws.filter { store.scale.grade(for: $0) == nil })).sorted()
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Grade scale").popText(.screenTitle)
                Text("Pick the scale your university uses, then change any letter or its points to match. Your GPA updates right away.")
                    .popText(.caption)

                PopSectionLabel(title: "Start from")
                PopChipPicker(options: GradeScale.presets.map(\.name) + (currentName == "Custom" ? ["Custom"] : []),
                              selection: Binding(get: { currentName }, set: choosePreset),
                              title: { $0 })

                if !lettersOffScale.isEmpty { offScaleWarning }

                PopSectionLabel(title: "Letters, best first")
                PopCard {
                    VStack(spacing: 0) {
                        header
                        ForEach($store.scale.grades) { $grade in
                            Rectangle().fill(Theme.hairline).frame(height: 1)
                            GradeScaleRow(grade: $grade, maxPoints: store.scale.maxPoints) {
                                store.scale.grades.removeAll { $0.id == grade.id }
                            }
                        }
                        Rectangle().fill(Theme.hairline).frame(height: 1)
                        PopAddRow(title: "Add a letter") {
                            let worst = store.scale.grades.filter { $0.kind != .noGPA }.last
                            let new = GradeScale.Grade(letter: "", points: 0, minScore: nil,
                                                       kind: worst?.kind == .failing ? .failing : .graded)
                            if let i = store.scale.grades.firstIndex(where: { $0.kind == .noGPA }) {
                                store.scale.grades.insert(new, at: i)
                            } else {
                                store.scale.grades.append(new)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                }

                Text("Top GPA on this scale: \(store.scale.maxPoints.gpaString). “From” is the lowest score out of 100 for that letter, shown for reference — you still enter the final letter yourself. Fail letters count in the GPA; No GPA letters (pass/fail, withdrawn) are recorded but never averaged.")
                    .popText(.caption)
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(pendingPreset.map { "Switch to \($0.name)?" } ?? "",
                            isPresented: Binding(get: { pendingPreset != nil },
                                                 set: { if !$0 { pendingPreset = nil } }),
                            titleVisibility: .visible,
                            presenting: pendingPreset) { preset in
            Button("Convert my grades") { apply(preset, convert: true) }
            Button("Keep my letters as they are") { apply(preset, convert: false) }
            Button("Cancel", role: .cancel) {}
        } message: { preset in
            Text("Some of your courses have letters that aren't on \(preset.name). Convert them to the nearest letter by GPA points, or keep them as they are — letters not on the scale are left out of your GPA.")
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Color.clear.frame(width: 30, height: 1)
            columnTitle("Letter").frame(width: 50, alignment: .leading)
            columnTitle("From").frame(width: 46, alignment: .leading)
            columnTitle("Points").frame(width: 50, alignment: .leading)
            columnTitle("Type")
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .accessibilityHidden(true)
    }

    private func columnTitle(_ t: String) -> some View {
        Text(t.uppercased())
            .font(PopFont.make(size: 11.5, weight: .heavy))
            .tracking(11.5 * 0.04)
            .foregroundStyle(Theme.muted)
    }

    private var offScaleWarning: some View {
        PopCard(fill: Theme.lemon) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Some grades aren't on this scale")
                    .font(PopFont.make(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("\(lettersOffScale.joined(separator: ", ")) \(lettersOffScale.count == 1 ? "is" : "are") saved on your courses but missing here, so \(lettersOffScale.count == 1 ? "it's" : "they're") left out of your GPA. Add \(lettersOffScale.count == 1 ? "it" : "them") below or set those courses' grades again.")
                    .font(PopFont.make(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
            }
            .padding(14)
        }
    }

    // MARK: Actions

    private func choosePreset(_ name: String) {
        guard name != currentName, let preset = GradeScale.presets.first(where: { $0.name == name }) else { return }
        let affected = courses.contains { c in
            guard let raw = c.letterGradeRaw else { return false }
            return preset.grade(for: raw) == nil
        }
        if affected { pendingPreset = preset } else { apply(preset, convert: false) }
    }

    private func apply(_ preset: GradeScale, convert: Bool) {
        let old = store.scale
        store.scale = preset.copy()
        pendingPreset = nil
        guard convert else { return }
        for course in courses {
            guard let raw = course.letterGradeRaw,
                  preset.grade(for: raw) == nil,
                  let was = old.grade(for: raw) else { continue }
            course.letterGradeRaw = Self.nearest(to: was, from: old, on: preset)?.letter ?? raw
        }
    }

    /// The letter on `new` worth the same share of the top GPA as `grade` was on `old`.
    static func nearest(to grade: GradeScale.Grade, from old: GradeScale, on new: GradeScale) -> GradeScale.Grade? {
        if grade.kind == .noGPA { return new.grades.first { $0.kind == .noGPA } }
        let counted = new.grades.filter { $0.kind != .noGPA }
        if grade.kind == .failing, grade.points == 0 {
            return counted.filter { $0.kind == .failing }.min { $0.points < $1.points } ?? counted.last
        }
        let target = grade.points / old.maxPoints * new.maxPoints
        return counted.filter { $0.points <= target + 0.001 }.max { $0.points < $1.points }
            ?? counted.min { $0.points < $1.points }
    }
}

/// One editable letter: badge, letter, lowest score, points, type, delete.
private struct GradeScaleRow: View {
    @Binding var grade: GradeScale.Grade
    let maxPoints: Double
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            PopGradeBadge(grade: grade.letter.isEmpty ? nil : LetterGrade(grade, max: maxPoints), size: 30)
            cell(TextField("A", text: $grade.letter)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled())
                .frame(width: 50)
                .accessibilityLabel("Letter")
            NumberCell(value: Binding(get: { grade.minScore }, set: { grade.minScore = $0 }),
                       placeholder: "–")
                .frame(width: 46)
                .accessibilityLabel("Lowest score for \(grade.letter)")
            NumberCell(value: Binding(get: { grade.points }, set: { grade.points = $0 ?? 0 }),
                       placeholder: "0")
                .frame(width: 50)
                .opacity(grade.kind == .noGPA ? 0.35 : 1)
                .accessibilityLabel("GPA points for \(grade.letter)")
            Menu {
                Picker("Type", selection: $grade.kind) {
                    ForEach(GradeScale.Grade.Kind.allCases) { Text($0.title).tag($0) }
                }
            } label: {
                Text(grade.kind.title)
                    .font(PopFont.make(size: 13, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 8)
                    .frame(height: 32)
                    .background(Capsule().fill(Theme.chip))
            }
            .accessibilityLabel("Type for \(grade.letter): \(grade.kind.title)")
            Spacer(minLength: 0)
            Button(action: onDelete) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.danger)
                    .frame(width: 28, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(grade.letter.isEmpty ? "this letter" : grade.letter)")
        }
        .padding(.vertical, 6)
    }

    private func cell(_ field: some View) -> some View {
        field
            .font(PopFont.make(size: 16, weight: .heavy))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 6)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.paper))
    }
}

/// A small decimal field that accepts "3,5" as well as "3.5"; empty = nil.
private struct NumberCell: View {
    @Binding var value: Double?
    var placeholder: String
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .keyboardType(.decimalPad)
            .focused($focused)
            .font(PopFont.make(size: 16, weight: .heavy))
            .foregroundStyle(Theme.ink)
            .monospacedDigit()
            .padding(.horizontal, 6)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.paper))
            .onAppear { text = value?.trimmedString ?? "" }
            .onChange(of: value) { _, new in
                if !focused { text = new?.trimmedString ?? "" }
            }
            .onChange(of: text) { _, new in
                let t = new.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
                if t.isEmpty { value = nil } else if let d = Double(t) { value = d }
            }
    }
}
