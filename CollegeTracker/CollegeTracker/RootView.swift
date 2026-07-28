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
    @Binding var selectedTab: Int

    private var cumulativeGPA: Double?  { GPACalculator.cumulative(semesters) }
    private var activeSemester: Semester? { semesters.first(where: { $0.isActive == true }) ?? semesters.last }
    private var upcomingItems: [AssessmentItem] {
        var result: [AssessmentItem] = []
        for semester in semesters {
            for course in semester.sortedCourses {
                for element in course.sortedElements {
                    for entry in element.sortedEntries {
                        guard !entry.isGraded else { continue }
                        result.append(AssessmentItem(
                            id: entry.persistentModelID,
                            entry: entry,
                            element: element,
                            course: course,
                            semester: semester
                        ))
                    }
                }
            }
        }
        // Tarihli olanları önce, tarihsizler sona
        return Array(result.sorted {
            switch ($0.entry.dueDate, $1.entry.dueDate) {
            case (let a?, let b?): return a < b
            case (_?, nil):        return true
            case (nil, _?):        return false
            case (nil, nil):       return false
            }
        }.prefix(3))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        metricsCard
                        upcomingSection
                        activeCoursesSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Academic Tracker")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: Course.self) { CourseDetailView(course: $0) }
        }
        .tint(Theme.accent)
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
                        color:     cumulativeGPA.map(Theme.gpaColor) ?? .secondary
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
                Button {
                    selectedTab = 1
                } label: {
                    Text("See All")
                        .font(.subheadline)
                        .foregroundStyle(Theme.accent)
                }
            }

            if upcomingItems.isEmpty {
                AppCard {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.checkmark")
                            .font(.title3)
                            .foregroundStyle(Theme.accent)
                        Text("No upcoming assessments")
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
