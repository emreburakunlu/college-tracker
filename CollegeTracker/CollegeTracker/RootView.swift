//
//  RootView.swift
//  CollegeTracker
//
//  Home — greeting, cumulative and term GPA cards, what's coming up, the
//  active semester's courses, and the "+" button. Sketch: Main.dc.html.
//

import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Semester.order) private var semesters: [Semester]
    @Query private var _entries: [GradeEntry]   // ensures upcoming re-renders on any entry change
    @Query private var profiles: [UserProfile]
    @Binding var selectedTab: PopTab
    @Environment(\.popTabBarLift) private var tabBarLift
    @State private var today: Date = .now
    @State private var showingProfile = false
    @State private var showingAddCourse = false
    @State private var showingQuickAdd = false
    @State private var showingImport = false
    @State private var showingAddChoice = false
    @State private var showingAssistant = false

    private var profile: UserProfile? { profiles.first }

    /// How many upcoming items Home shows before "See all".
    private static let previewLimit = 3

    private var cumulativeGPA: Double?  { GPACalculator.cumulative(semesters) }
    private var activeSemester: Semester? { semesters.first(where: { $0.isActive == true }) ?? semesters.last }

    /// Everything still ahead of us — same rule the Calendar tab uses.
    private var allUpcoming: [AssessmentItem] {
        UpcomingFeed.items(in: semesters, today: today)
    }

    private var upcomingItems: [AssessmentItem] {
        Array(allUpcoming.prefix(Self.previewLimit))
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        greetingHeader
                        gpaCards
                        upcomingSection
                        coursesSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    // Leaves room to scroll the last course out from under the "+".
                    .padding(.bottom, 80)
                }
                // Paper strip behind the status bar so scrolled cards don't
                // run under the clock.
                .safeAreaInset(edge: .top, spacing: 0) {
                    Color.clear.frame(height: 0)
                        .background(Theme.paper.ignoresSafeArea(edges: .top))
                }

                PopFAB(accessibilityLabel: fabLabel, action: add)
                    .padding(.trailing, 22)
                    .padding(.bottom, tabBarLift + 22)
            }
            .background(Theme.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Course.self) { CourseDetailView(course: $0) }
            .sheet(isPresented: $showingProfile) {
                if let profile {
                    ProfileView(profile: profile)
                }
            }
            .sheet(isPresented: $showingAddCourse) {
                CourseFormView(semester: activeSemester)
            }
            .sheet(isPresented: $showingQuickAdd) {
                QuickAddSheet()
            }
            .sheet(isPresented: $showingAssistant) {
                AssistantView()
            }
            .sheet(isPresented: $showingImport) {
                if let activeSemester { SyllabusImportView(semester: activeSemester) }
            }
            .confirmationDialog("Add a course", isPresented: $showingAddChoice, titleVisibility: .visible) {
                Button("Import from a syllabus") { showingImport = true }
                Button("Add by hand") { showingAddCourse = true }
            }
            // Make sure the row exists before anything tries to bind to it —
            // creating it lazily inside a sheet builder would mutate the
            // context mid-render.
            .task { _ = UserProfile.current(in: context) }
        }
        .tint(Theme.grape)
        .tracksToday($today)
    }

    /// "+" logs a score. Until there is something to log it into, it helps
    /// set that up instead: no semester → Semesters tab, no courses → new course.
    private func add() {
        guard let semester = activeSemester else {
            selectedTab = .semesters
            return
        }
        if semester.courses.isEmpty {
            showingAddChoice = true
        } else {
            showingQuickAdd = true
        }
    }

    private var fabLabel: String {
        guard let semester = activeSemester else { return "Add a semester" }
        return semester.courses.isEmpty ? "Add a course" : "Add a score"
    }

    // MARK: - Greeting header

    private var greetingHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(dayGreeting)
                    .font(PopTextStyle.body.font)
                    .foregroundStyle(Theme.muted)
                Text(greetingName)
                    .popText(.screenTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer()
            Button { showingAssistant = true } label: {
                Image(systemName: "sparkles")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Theme.white))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.button))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Assistant")
            Button { showingProfile = true } label: {
                PopAvatar(profile: profile, size: 48)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
    }

    /// "Hey, Emre", or a neutral greeting before a name has been set.
    private var greetingName: String {
        let first = profile?.firstName ?? ""
        return first.isEmpty ? "Hey there" : "Hey, \(first)"
    }

    /// "Tuesday afternoon".
    private var dayGreeting: String {
        let weekday = today.formatted(.dateTime.weekday(.wide))
        let part: String
        switch Calendar.current.component(.hour, from: today) {
        case 5..<12:  part = "morning"
        case 12..<18: part = "afternoon"
        case 18..<23: part = "evening"
        default:      part = "night"
        }
        return "\(weekday) \(part)"
    }

    // MARK: - GPA cards

    private var gpaCards: some View {
        HStack(alignment: .top, spacing: 12) {
            GPAHeroCard(
                title: "Cumulative GPA",
                gpa: cumulativeGPA,
                caption: "out of 4.00",
                fill: Theme.grape,
                text: Theme.white,
                track: Theme.white.opacity(0.28),
                bar: Theme.lemon,
                tilt: Theme.Tilt.cumulative
            )
            GPAHeroCard(
                title: "This term",
                gpa: activeSemester?.gpa,
                caption: activeSemester?.name ?? "No semester yet",
                fill: Theme.mint,
                text: Theme.ink,
                track: Theme.ink.opacity(0.18),
                bar: Theme.ink,
                tilt: Theme.Tilt.term
            )
        }
        .padding(.vertical, 4)
    }

    // MARK: - Coming up

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // "See all" only when there is more than the preview shows.
            if allUpcoming.count > upcomingItems.count {
                PopSectionHeader(title: "Coming up",
                                 actionTitle: "See all \(allUpcoming.count)",
                                 action: { selectedTab = .calendar })
            } else {
                PopSectionHeader(title: "Coming up")
            }

            if upcomingItems.isEmpty {
                PopCard {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.checkmark")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nothing coming up").popText(.cardTitle)
                            Text("Dated items you haven't graded yet show up here.")
                                .popText(.caption)
                        }
                    }
                    .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                }
            } else {
                ForEach(Array(upcomingItems.enumerated()), id: \.element.id) { index, item in
                    Button { selectedTab = .calendar } label: {
                        UpcomingCard(item: item, highlighted: index == 0)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Active semester courses

    private var coursesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            PopSectionHeader(title: activeSemester?.name ?? "Courses")

            if let semester = activeSemester {
                if semester.courses.isEmpty {
                    emptyCard(icon: "books.vertical",
                              title: "No courses yet",
                              message: "Tap + to add your first course.")
                } else {
                    ForEach(Array(semester.sortedCourses.enumerated()), id: \.element.id) { index, course in
                        NavigationLink(value: course) {
                            PopCourseRow(course: course, accentIndex: index)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Button { selectedTab = .semesters } label: {
                    emptyCard(icon: "calendar.badge.plus",
                              title: "No semester yet",
                              message: "Add one in the Semesters tab.")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func emptyCard(icon: String, title: String, message: String) -> some View {
        PopCard {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.ink)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).popText(.cardTitle)
                    Text(message).popText(.caption)
                }
            }
            .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        }
    }
}

// MARK: - GPA hero card

private struct GPAHeroCard: View {
    let title: String
    let gpa: Double?
    let caption: String
    let fill: Color
    let text: Color
    let track: Color
    let bar: Color
    let tilt: Double

    var body: some View {
        PopHeroCard(fill: fill, tilt: tilt) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(PopTextStyle.meta.font)
                    .lineLimit(1)
                if let gpa {
                    Text(gpa.gpaString)
                        .popText(.hero, color: text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    // A dash at hero size reads as a bar, so say it in words
                    // at the numeral's height.
                    Text("No grades yet")
                        .font(PopFont.make(size: 22, weight: .heavy))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(height: 58, alignment: .leading)
                }
                PopProgressBar(fraction: (gpa ?? 0) / 4.0, track: track, fill: bar)
                    .padding(.top, 8)
                Text(caption)
                    .font(PopTextStyle.caption.font)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(gpa?.gpaString ?? "not available") out of 4, \(caption)")
    }
}

// MARK: - Upcoming card

struct UpcomingCard: View {
    let item: AssessmentItem
    /// The next item is the lemon card; the rest are plain white cards.
    let highlighted: Bool

    private static let weekdayFormat = Date.FormatStyle().weekday(.abbreviated)
    private static let dayFormat     = Date.FormatStyle().day(.defaultDigits)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        HStack(spacing: 14) {
            VStack(spacing: 1) {
                Text(item.dueDate.formatted(Self.weekdayFormat).uppercased())
                    .font(PopFont.make(size: 11, weight: .semibold))
                Text(item.dueDate.formatted(Self.dayFormat))
                    .font(PopFont.make(size: 22, weight: .heavy))
            }
            .foregroundStyle(Theme.lemon)
            .frame(width: 52, height: 52)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.ink))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.element.label(for: item.entry))
                    .font(PopFont.make(size: 17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(courseLine)
                    .font(PopTextStyle.meta.font)
                    .foregroundStyle(highlighted ? Theme.ink : Theme.muted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            PopStatusPill(status: item.entry.status,
                          fill: highlighted ? Theme.white : Theme.chip)
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        .background(shape.fill(highlighted ? Theme.lemon : Theme.white))
        .overlay(shape.strokeBorder(highlighted ? .clear : Theme.ink, lineWidth: Theme.Border.card))
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }

    private var courseLine: String {
        let course = item.course
        if course.code.isEmpty || course.name.isEmpty { return course.displayCode }
        return "\(course.code) · \(course.name)"
    }
}
