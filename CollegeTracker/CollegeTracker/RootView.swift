//
//  RootView.swift
//  CollegeTracker
//
//  Dashboard — GPA rings, upcoming events, active semester courses.
//

import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Semester.order) private var semesters: [Semester]
    @Query private var _entries: [GradeEntry]   // ensures upcoming re-renders on any entry change
    @Query private var profiles: [UserProfile]
    @Binding var selectedTab: Int
    @State private var today: Date = .now
    @State private var showingProfile = false

    private var profile: UserProfile? { profiles.first }

    /// How many upcoming items the dashboard shows before "See All".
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
            ZStack {
                AppBackground()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        greetingHeader
                        metricsCard
                        upcomingSection
                        activeCoursesSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Academic Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Course.self) { CourseDetailView(course: $0) }
            .sheet(isPresented: $showingProfile) {
                if let profile {
                    ProfileView(profile: profile)
                }
            }
            // Make sure the row exists before anything tries to bind to it —
            // creating it lazily inside a sheet builder would mutate the
            // context mid-render.
            .task { _ = UserProfile.current(in: context) }
        }
        .tint(Theme.accent)
        .tracksToday($today)
    }

    // MARK: - Greeting header

    private var greetingHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(timeOfDayGreeting)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(greetingName)
                    .font(.title.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer()
            Button { showingProfile = true } label: {
                AvatarView(profile: profile, size: 46)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
        .padding(.top, 4)
        .padding(.bottom, 2)
    }

    /// The person's first name, or a neutral fallback before they've set one.
    private var greetingName: String {
        let first = profile?.firstName ?? ""
        return first.isEmpty ? "Welcome back" : first
    }

    private var timeOfDayGreeting: String {
        switch Calendar.current.component(.hour, from: today) {
        case 5..<12:  return "Good morning"
        case 12..<18: return "Good afternoon"
        case 18..<23: return "Good evening"
        default:      return "Still up?"
        }
    }

    // MARK: - Metrics card

    private var metricsCard: some View {
        AppCard {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    MetricRing(
                        fraction:  (cumulativeGPA ?? 0) / 4.0,
                        label:     "Cumulative",
                        valueText: cumulativeGPA?.gpaString ?? "—",
                        color:     cumulativeGPA.map(Theme.gpaColor) ?? Theme.neutral
                    )
                    Divider()
                    MetricRing(
                        fraction:  (activeSemester?.gpa ?? 0) / 4.0,
                        label:     "This Term",
                        valueText: activeSemester?.gpa?.gpaString ?? "—",
                        color:     Theme.ringTerm
                    )
                }
            }
        }
    }

    // MARK: - Upcoming events

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Upcoming")
                    .font(.title3.weight(.bold))
                Spacer()
                // Only worth offering when there is more than the preview shows.
                if allUpcoming.count > upcomingItems.count {
                    Button {
                        selectedTab = 1
                    } label: {
                        Text("See All \(allUpcoming.count)")
                            .font(.subheadline)
                            .foregroundStyle(Theme.accent)
                    }
                }
            }

            if upcomingItems.isEmpty {
                AppCard {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.checkmark")
                            .font(.title3)
                            .foregroundStyle(Theme.accent)
                        Text("Nothing coming up")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                }
            } else {
                ForEach(upcomingItems) { item in
                    AssessmentRowCard(item: item, onTap: { selectedTab = 1 })
                }
            }
        }
    }

    // MARK: - Active semester courses

    private var activeCoursesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(activeSemester.map { "\($0.name)" } ?? "Active Semester")
                .font(.title3.weight(.bold))

            if let semester = activeSemester {
                if semester.courses.isEmpty {
                    AppCard {
                        VStack(spacing: 12) {
                            Image(systemName: "books.vertical")
                                .font(.system(size: 34))
                                .foregroundStyle(Theme.accent)
                            Text("No courses yet")
                                .font(.headline)
                            Text("Add courses in the Semesters tab")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(32)
                    }
                } else {
                    ForEach(semester.sortedCourses) { course in
                        NavigationLink(value: course) {
                            CourseCard(course: course)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                AppCard {
                    VStack(spacing: 12) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 34))
                            .foregroundStyle(Theme.accent)
                        Text("No active semester")
                            .font(.headline)
                        Text("Add a semester in the Semesters tab")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                }
            }
        }
    }
}
