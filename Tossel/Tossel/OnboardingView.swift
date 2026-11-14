//
//  OnboardingView.swift
//  Tossel
//
//  First-launch flow: three intro pages, then "Who's studying?" — the
//  profile step with the sample-data / fresh-start choice.
//  Sketches: PopWelcome.dc.html, PopProfile.dc.html.
//

import SwiftUI
import SwiftData
import PhotosUI

// MARK: - Intro page content

private struct IntroPage: Identifiable {
    let id: Int
    let title: String
    let body: String
}

private let introPages: [IntroPage] = [
    IntroPage(id: 0,
              title: "Your grades, finally fun.",
              body: "Courses, exams and GPA in one place. Everything stays on your phone."),
    IntroPage(id: 1,
              title: "Graded the way your instructor counts.",
              body: "Weight each element by percentage, or add raw points directly — whichever your course actually uses."),
    IntroPage(id: 2,
              title: "See what's coming, not what's gone.",
              body: "Home shows the next assessments ahead of you, and you can get a reminder the day before.")
]

// MARK: - Flow

struct OnboardingView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    @State private var step = 0
    @State private var name = ""
    @State private var school = ""
    @State private var department = ""
    @State private var startYear = 0
    @State private var avatarData: Data?
    @State private var photoItem: PhotosPickerItem?
    @State private var seedSampleData = false
    @Bindable private var gradeScale = GradeScaleStore.shared

    /// Intro pages, then the profile step.
    private var lastStep: Int { introPages.count }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            TabView(selection: $step) {
                ForEach(introPages) { page in
                    introView(page).tag(page.id)
                }
                profileStep.tag(lastStep)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.easeInOut(duration: 0.28), value: step)
        }
        .tint(Theme.grape)
        .onChange(of: photoItem) { _, item in loadPhoto(item) }
        .onAppear(perform: prefillFromProfile)
    }

    /// When the welcome is replayed from Settings, start from what's already
    /// saved so finishing doesn't blank the profile.
    private func prefillFromProfile() {
        let existing = (try? context.fetch(FetchDescriptor<UserProfile>()))?.first
        guard let existing else { return }
        if !existing.name.isEmpty { name = existing.name }
        if !existing.school.isEmpty { school = existing.school }
        if !existing.department.isEmpty { department = existing.department }
        if existing.startYear > 0 { startYear = existing.startYear }
    }

    // MARK: - Intro page

    private func introView(_ page: IntroPage) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            IntroArt(page: page.id)
                .frame(height: 360)
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            Text(page.title)
                .font(PopFont.make(size: 46, weight: .heavy))
                .tracking(46 * -0.03)
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(page.body)
                .font(PopFont.make(size: 17, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                HStack(spacing: 8) {
                    ForEach(introPages) { p in
                        Capsule()
                            .fill(p.id == step ? Theme.ink : Theme.hairline)
                            .frame(width: p.id == step ? 28 : 10, height: 10)
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: step)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Page \(step + 1) of \(introPages.count)")
                Spacer()
                Button { step += 1 } label: {
                    HStack(spacing: 8) {
                        Text("Next")
                        Image(systemName: "arrow.right").font(.system(size: 17, weight: .heavy))
                    }
                }
                .buttonStyle(PopPillButtonStyle(fullWidth: false))
            }
            .padding(.top, 10)

            // A skip that lands on the profile step rather than bypassing it —
            // the profile is quick and the app is friendlier when it knows you.
            Button("Skip intro") { step = lastStep }
                .font(PopFont.make(size: 15, weight: .heavy))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }

    // MARK: - Profile step

    private var profileStep: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        avatar
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Choose a profile photo")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Who's studying?")
                            .popText(.screenTitle)
                            .minimumScaleFactor(0.7)
                            .accessibilityAddTraits(.isHeader)
                        Text("Takes 20 seconds. You can change it later.")
                            .font(PopFont.make(size: 14.5, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                }

                VStack(spacing: 12) {
                    PopTextField(label: "Your name", placeholder: "Your full name", text: $name)
                    PopTextField(label: "School", placeholder: "Your university", text: $school)
                    PopTextField(label: "Department", placeholder: "Your major", text: $department)
                }

                StartYearChips(year: $startYear)

                VStack(alignment: .leading, spacing: 6) {
                    Text("GRADE SCALE")
                        .font(PopFont.make(size: 13, weight: .heavy))
                        .tracking(13 * 0.04)
                        .foregroundStyle(Theme.muted)
                    PopChipPicker(options: GradeScale.presets.map(\.name),
                                  selection: Binding(
                                    get: { gradeScale.scale.matchingPreset?.name ?? "" },
                                    set: { name in
                                        if let p = GradeScale.presets.first(where: { $0.name == name }) {
                                            gradeScale.scale = p.copy()
                                        }
                                    }),
                                  title: { $0 })
                    Text("The letters your university gives. You can fine-tune them in Settings.")
                        .font(PopFont.make(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("START WITH")
                        .font(PopFont.make(size: 13, weight: .heavy))
                        .tracking(13 * 0.04)
                        .foregroundStyle(Theme.muted)
                    HStack(spacing: 10) {
                        startOption("Sample data", "Look around first", isOn: seedSampleData) {
                            seedSampleData = true
                        }
                        startOption("Fresh start", "Add my own courses", isOn: !seedSampleData) {
                            seedSampleData = false
                        }
                    }
                }

                Button("Let's go", action: finish)
                    .buttonStyle(.popPillWide)
                    .padding(.top, 8)
                Button("Skip for now", action: finish)
                    .font(PopFont.make(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var avatar: some View {
        ZStack {
            Circle().fill(Theme.lemon)
            if let avatarData, let image = UIImage(data: avatarData) {
                Image(uiImage: image).resizable().scaledToFill()
            } else if !initials.isEmpty {
                Text(initials).font(PopFont.make(size: 28, weight: .heavy)).foregroundStyle(Theme.ink)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
        }
        .frame(width: 78, height: 78)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.button))
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "camera.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Theme.tangerine))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.button))
                .offset(x: 2, y: 2)
        }
    }

    /// Same rule as UserProfile.initials, for the name being typed.
    private var initials: String {
        let parts = name.split(separator: " ").map(String.init)
        guard let first = parts.first else { return "" }
        if parts.count == 1 { return String(first.prefix(1)).uppercased() }
        return (String(first.prefix(1)) + String(parts[parts.count - 1].prefix(1))).uppercased()
    }

    private func startOption(_ title: String, _ detail: String, isOn: Bool,
                             action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(PopFont.make(size: 16, weight: .heavy))
                Text(detail).font(PopFont.make(size: 12.5, weight: .semibold))
                    .foregroundStyle(isOn ? Theme.ink : Theme.muted)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
            .background(shape.fill(isOn ? Theme.lemon : Theme.white))
            .overlay(shape.strokeBorder(isOn ? Theme.ink : Theme.hairline,
                                        lineWidth: isOn ? Theme.Border.button : Theme.Border.card))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .animation(.easeInOut(duration: 0.18), value: isOn)
    }

    // MARK: - Actions

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data),
               let jpeg = image.resizedTo(maxDimension: 512).jpegData(compressionQuality: 0.8) {
                avatarData = jpeg
            }
        }
    }

    private func finish() {
        let profile = UserProfile.current(in: context)
        profile.name       = name.trimmingCharacters(in: .whitespaces)
        profile.school     = school.trimmingCharacters(in: .whitespaces)
        profile.department = department.trimmingCharacters(in: .whitespaces)
        profile.startYear  = startYear
        if let avatarData { profile.avatarData = avatarData }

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

// MARK: - Intro illustrations

/// The tilted-shape collages behind each intro page. Decorative only —
/// built from Pop shapes, not from anyone's data.
private struct IntroArt: View {
    let page: Int

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .topLeading) {
                switch page {
                case 0:
                    tiltedCard(Theme.grape, w * 0.5, 190, -8, x: w * 0.04, y: 40) {
                        VStack(alignment: .leading) {
                            Text("GPA").font(PopFont.make(size: 15, weight: .semibold))
                            Spacer()
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.system(size: 64, weight: .heavy))
                        }
                        .foregroundStyle(Theme.white)
                    }
                    circleBadge(Theme.mint, "AA", 132, 7, x: w - 132 - 12, y: 0)
                    pill(Theme.lemon, "Midterm", "Studying", 4, x: w - 230 - 8, y: 190)
                    square(Theme.tangerine, 70, -12, x: w * 0.08, y: 262)
                case 1:
                    tiltedCard(Theme.tangerine, w * 0.55, 170, 6, x: w * 0.35, y: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Final 40%").font(PopFont.make(size: 20, weight: .heavy))
                            Text("Midterm 30%").font(PopFont.make(size: 20, weight: .heavy))
                            Text("Quiz 10%").font(PopFont.make(size: 20, weight: .heavy))
                        }
                        .foregroundStyle(Theme.ink)
                    }
                    circleBadge(Theme.lilac, "%", 120, -8, x: w * 0.02, y: 70)
                    pill(Theme.mint, "Lab 4", "+ 4 points", -4, x: w * 0.06, y: 230)
                    square(Theme.lemon, 64, 14, x: w - 64 - 20, y: 250)
                default:
                    tiltedCard(Theme.ink, w * 0.42, 150, -6, x: w * 0.06, y: 30) {
                        VStack(alignment: .leading) {
                            Text("FRI").font(PopFont.make(size: 18, weight: .semibold))
                            Text("16").font(PopFont.make(size: 64, weight: .heavy))
                        }
                        .foregroundStyle(Theme.lemon)
                    }
                    circleBadge(Theme.tangerine, "!", 110, 9, x: w - 110 - 20, y: 10)
                    pill(Theme.lemon, "Midterm 2", "Tomorrow", 3, x: w - 230 - 10, y: 200)
                    square(Theme.grape, 60, -10, x: w * 0.12, y: 270)
                }
            }
        }
    }

    private func tiltedCard<C: View>(_ fill: Color, _ width: CGFloat, _ height: CGFloat, _ angle: Double,
                                     x: CGFloat, y: CGFloat, @ViewBuilder content: () -> C) -> some View {
        content()
            .padding(20)
            .frame(width: width, height: height, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 36, style: .continuous).fill(fill))
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }

    private func circleBadge(_ fill: Color, _ text: String, _ size: CGFloat, _ angle: Double,
                             x: CGFloat, y: CGFloat) -> some View {
        Text(text)
            .font(PopFont.make(size: size * 0.44, weight: .heavy))
            .foregroundStyle(Theme.ink)
            .frame(width: size, height: size)
            .background(Circle().fill(fill))
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }

    private func pill(_ fill: Color, _ title: String, _ detail: String, _ angle: Double,
                      x: CGFloat, y: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(PopFont.make(size: 20, weight: .heavy))
            Text(detail).font(PopFont.make(size: 13.5, weight: .semibold))
        }
        .foregroundStyle(Theme.ink)
        .padding(EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18))
        .frame(width: 230, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(fill))
        .rotationEffect(.degrees(angle))
        .offset(x: x, y: y)
    }

    private func square(_ fill: Color, _ size: CGFloat, _ angle: Double, x: CGFloat, y: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(fill)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.ink, lineWidth: 3))
            .frame(width: size, height: size)
            .rotationEffect(.degrees(angle))
            .offset(x: x, y: y)
    }
}
