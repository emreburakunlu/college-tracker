//
//  OnboardingView.swift
//  CollegeTracker
//
//  First-launch welcome flow: three swipeable intro pages followed by a short
//  profile form, where you also choose whether to start with sample data or
//  an empty slate.
//
//  Completion is recorded in @AppStorage("hasCompletedOnboarding"), so this is
//  shown exactly once. Settings → "Replay Welcome" can bring it back.
//

import SwiftUI
import SwiftData

// MARK: - Intro page content

private struct IntroPage: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let body: String
    let tint: (Palette) -> Color
}

private let introPages: [IntroPage] = [
    IntroPage(
        icon: "square.and.pencil",
        title: "Keep every grade in one place",
        body: "Add your courses, then log each homework, quiz, lab, midterm and final as it happens.",
        tint: { $0.accent }
    ),
    IntroPage(
        icon: "function",
        title: "Grades the way your instructor counts them",
        body: "Weight each element by percentage, or add raw points directly — whichever your course actually uses.",
        tint: { $0.info }
    ),
    IntroPage(
        icon: "calendar.badge.clock",
        title: "See what's coming, not what's gone",
        body: "Your dashboard shows the next three assessments ahead of you. Everything finished stays on the course page.",
        tint: { $0.success }
    )
]

// MARK: - Flow

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    @State private var step = 0
    @State private var name = ""
    @State private var school = "İztech"
    @State private var department = ""
    @State private var startYearText = ""
    @State private var seedSampleData = true

    /// Intro pages, then the profile step.
    private var lastStep: Int { introPages.count }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                TabView(selection: $step) {
                    ForEach(Array(introPages.enumerated()), id: \.offset) { index, page in
                        introView(page).tag(index)
                    }
                    profileStep.tag(lastStep)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.28), value: step)

                footer
            }
        }
        .tint(Theme.accent)
    }

    // MARK: - Intro page

    private func introView(_ page: IntroPage) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            ZStack {
                Circle()
                    .fill(page.tint(Theme.palette).opacity(0.14))
                    .frame(width: 168, height: 168)
                Circle()
                    .fill(page.tint(Theme.palette).opacity(0.10))
                    .frame(width: 214, height: 214)
                Image(systemName: page.icon)
                    .font(.system(size: 64, weight: .light))
                    .foregroundStyle(page.tint(Theme.palette))
            }
            .padding(.bottom, 44)

            Text(page.title)
                .font(.title.weight(.bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 32)

            Text(page.body)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 36)
                .padding(.top, 12)

            Spacer(minLength: 24)
        }
    }

    // MARK: - Profile step

    private var profileStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    Text("Nice to meet you")
                        .font(.title.weight(.bold))
                    Text("Just a couple of details. You can change all of this later.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 28)
                .padding(.horizontal, 28)

                AppCard {
                    VStack(spacing: 0) {
                        onboardingField("Name", "Emre Burak Ünlü",
                                        text: $name, capitalization: .words)
                        Divider().padding(.leading, 18)
                        onboardingField("School", "İztech",
                                        text: $school, capitalization: .words)
                        Divider().padding(.leading, 18)
                        onboardingField("Department", "Computer Engineering",
                                        text: $department, capitalization: .words)
                        Divider().padding(.leading, 18)
                        onboardingField("Start year", "2024",
                                        text: $startYearText,
                                        capitalization: .never,
                                        keyboard: .numberPad)
                    }
                }
                .padding(.horizontal, 16)

                AppCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How would you like to start?")
                            .font(.subheadline.weight(.semibold))

                        startOption(
                            title: "With sample data",
                            detail: "Four finished semesters of İztech CENG courses to explore.",
                            isOn: seedSampleData
                        ) { seedSampleData = true }

                        startOption(
                            title: "Empty",
                            detail: "A clean slate — add your own semesters and courses.",
                            isOn: !seedSampleData
                        ) { seedSampleData = false }
                    }
                    .padding(18)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
    }

    private func onboardingField(_ label: String,
                                 _ placeholder: String,
                                 text: Binding<String>,
                                 capitalization: TextInputAutocapitalization,
                                 keyboard: UIKeyboardType = .default) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 104, alignment: .leading)
            TextField(placeholder, text: text)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
                .keyboardType(keyboard)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private func startOption(title: String,
                             detail: String,
                             isOn: Bool,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isOn ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn ? Theme.accent : Theme.neutral)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isOn ? Theme.accent.opacity(0.08) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isOn ? Theme.accent.opacity(0.35) : Theme.neutral.opacity(0.22),
                                  lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.18), value: isOn)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 14) {
            HStack(spacing: 7) {
                ForEach(0...lastStep, id: \.self) { index in
                    Capsule()
                        .fill(index == step ? Theme.accent : Theme.neutral.opacity(0.30))
                        .frame(width: index == step ? 22 : 7, height: 7)
                        .animation(.easeInOut(duration: 0.25), value: step)
                }
            }

            Button(action: advance) {
                Text(step == lastStep ? "Get started" : "Continue")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Theme.brandGradient)
                    )
                    .shadow(color: Theme.accent.opacity(0.30), radius: 8, y: 4)
            }
            .buttonStyle(.plain)

            // A skip that lands on the profile step rather than bypassing it —
            // the profile is quick and the app is friendlier when it knows you.
            Button(step == lastStep ? "Skip for now" : "Skip intro") {
                if step == lastStep { finish() } else { step = lastStep }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 18)
    }

    // MARK: - Actions

    private func advance() {
        if step < lastStep {
            step += 1
        } else {
            finish()
        }
    }

    private func finish() {
        let profile = UserProfile.current(in: context)
        profile.name       = name.trimmingCharacters(in: .whitespaces)
        profile.school     = school.trimmingCharacters(in: .whitespaces)
        profile.department = department.trimmingCharacters(in: .whitespaces)
        profile.startYear  = Int(startYearText.trimmingCharacters(in: .whitespaces)) ?? 0

        if seedSampleData {
            let existing = (try? context.fetch(FetchDescriptor<Semester>())) ?? []
            if existing.isEmpty { MockDataSeeder.seed(context: context) }
        }

        try? context.save()
        withAnimation(.easeInOut(duration: 0.3)) {
            hasCompletedOnboarding = true
        }
    }
}
