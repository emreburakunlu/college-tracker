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

// MARK: - Upcoming feed

/// Single source of truth for "what's coming up", shared by the dashboard and
/// the Calendar tab so the two can never disagree.
///
/// An assessment counts as upcoming only when it has a due date that falls on
/// or after today **and** it hasn't been graded yet. Anything in the past —
/// including past items that were never marked — is history, not upcoming.
enum UpcomingFeed {

    static func items(in semesters: [Semester], today: Date) -> [AssessmentItem] {
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: today)
        var result: [AssessmentItem] = []

        for semester in semesters {
            for course in semester.sortedCourses {
                for element in course.sortedElements {
                    for entry in element.sortedEntries {
                        guard !entry.isGraded,
                              let due = entry.dueDate,
                              cal.startOfDay(for: due) >= startOfToday
                        else { continue }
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
        return result.sorted { $0.dueDate < $1.dueDate }
    }

    /// Groups upcoming items into day buckets, earliest day first.
    static func groupedByDay(_ items: [AssessmentItem]) -> [(date: Date, items: [AssessmentItem])] {
        var dict: [Date: [AssessmentItem]] = [:]
        for item in items {
            dict[Calendar.current.startOfDay(for: item.dueDate), default: []].append(item)
        }
        return dict.keys.sorted().map { (date: $0, items: dict[$0]!) }
    }
}

// MARK: - Day-change tracking

/// Keeps a view's notion of "today" accurate: it is recomputed when the view
/// appears, when the app returns to the foreground, and when the system
/// crosses midnight — so a dashboard left open overnight doesn't go stale.
struct TodayTracker: ViewModifier {
    @Binding var today: Date
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear { today = .now }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { today = .now }
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                today = .now
            }
    }
}

extension View {
    func tracksToday(_ today: Binding<Date>) -> some View {
        modifier(TodayTracker(today: today))
    }
}

// MARK: - View

struct CalendarView: View {
    @Query(sort: \Semester.order) private var semesters: [Semester]
    @Query private var _entries: [GradeEntry]   // ensures view re-renders on any entry change
    @State private var editingEntry: GradeEntry?
    @State private var today: Date = .now

    private var items: [AssessmentItem] {
        UpcomingFeed.items(in: semesters, today: today)
    }

    private var grouped: [(date: Date, items: [AssessmentItem])] {
        UpcomingFeed.groupedByDay(items)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                Group {
                    if items.isEmpty {
                        emptyState
                    } else {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 24) {
                                ForEach(grouped, id: \.date) { group in
                                    daySection(group.date, items: group.items)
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
        .tracksToday($today)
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
            Text("Nothing scheduled from today onwards.\nPast and graded assessments live on each course page.")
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
                    IconTile(systemImage: item.element.category.systemImage, size: 42)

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
