//
//  CalendarView.swift
//  CollegeTracker
//
//  Upcoming assessments across all courses, sorted and grouped by date.
//

import SwiftUI
import SwiftData

// MARK: - Data model

struct AssessmentItem: Identifiable {
    let id: PersistentIdentifier
    let entry:    GradeEntry
    let element:  GradeElement
    let course:   Course
    let semester: Semester
    var dueDate:  Date { entry.dueDate ?? .distantFuture }
}

// MARK: - View

struct CalendarView: View {
    @Query(sort: \Semester.order) private var semesters: [Semester]
    @Query private var _entries: [GradeEntry]   // ensures view re-renders on any entry change
    @State private var editingEntry: GradeEntry?

    private var allItems: [AssessmentItem] {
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
        return result
    }

    private var datedItems: [AssessmentItem] {
        allItems.filter { $0.entry.dueDate != nil }.sorted { $0.dueDate < $1.dueDate }
    }

    private var undatedItems: [AssessmentItem] {
        allItems.filter { $0.entry.dueDate == nil }
    }

    private var grouped: [(date: Date, items: [AssessmentItem])] {
        var dict: [Date: [AssessmentItem]] = [:]
        for item in datedItems {
            let day = Calendar.current.startOfDay(for: item.dueDate)
            dict[day, default: []].append(item)
        }
        return dict.keys.sorted().map { day in (date: day, items: dict[day]!) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                Group {
                    if allItems.isEmpty {
                        emptyState
                    } else {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 24) {
                                ForEach(grouped, id: \.date) { group in
                                    daySection(group.date, items: group.items)
                                }
                                if !undatedItems.isEmpty {
                                    undatedSection
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 40)
                        }
                    }
                }
            }
            .navigationTitle("Calendar")
            .navigationBarTitleDisplayMode(.large)
            .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
        }
        .tint(Theme.accent)
    }

    private var undatedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Unscheduled")
                .font(.headline.weight(.bold))
                .foregroundStyle(.secondary)
            VStack(spacing: 8) {
                ForEach(undatedItems) { item in
                    AssessmentRowCard(item: item) { editingEntry = item.entry }
                }
            }
        }
    }

    // MARK: - Day section

    private func daySection(_ date: Date, items: [AssessmentItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text(dayLabel(date))
                    .font(.headline.weight(.bold))
                Text(date.formatted(.dateTime.month(.abbreviated).day()))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 8) {
                ForEach(items) { item in
                    AssessmentRowCard(item: item) { editingEntry = item.entry }
                }
            }
        }
    }

    private func dayLabel(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date)    { return "Today" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        return date.formatted(.dateTime.weekday(.wide))
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.checkmark")
                .font(.system(size: 52))
                .foregroundStyle(Theme.accent)
            Text("All clear!")
                .font(.title3.weight(.semibold))
            Text("No upcoming assessments.\nAdd dates to course entries to see them here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}

// MARK: - Assessment row card

struct AssessmentRowCard: View {
    let item: AssessmentItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            AppCard {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Theme.accent.opacity(0.10))
                            .frame(width: 40, height: 40)
                        Image(systemName: item.element.category.systemImage)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.element.label(for: item.entry))
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 6) {
                            Text(item.course.displayCode)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.accent)
                            Text("·").foregroundStyle(.tertiary)
                            Text(item.semester.name)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        if item.entry.isGraded, let score = item.entry.score {
                            Text(score.trimmedString)
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(Theme.scoreColor(score))
                            Text("/100")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else {
                            StatusChip(status: item.entry.status)
                        }
                    }
                }
                .padding(14)
            }
        }
        .buttonStyle(.plain)
    }
}
