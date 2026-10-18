//
//  CalendarView.swift
//  Tossel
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

/// Week strip + agenda of everything still ahead, grouped by day.
/// Sketch: PopCalendar.dc.html.
///
/// The strip starts on the current week and only moves forward — the agenda
/// shows what's upcoming (UpcomingFeed), and history lives on each course page.
struct CalendarView: View {
    @Query(sort: \Semester.order) private var semesters: [Semester]
    @Query private var _entries: [GradeEntry]   // ensures view re-renders on any entry change
    @State private var editingEntry: GradeEntry?
    @State private var today: Date = .now
    /// First day of the week the strip shows.
    @State private var weekStart: Date = CalendarView.startOfWeek(.now)
    @State private var selectedDay: Date = Calendar.current.startOfDay(for: .now)
    @AppStorage("calendarMode") private var mode = "list"

    private var items: [AssessmentItem] {
        UpcomingFeed.items(in: semesters, today: today)
    }

    /// Agenda from the selected day onwards.
    private var grouped: [(date: Date, items: [AssessmentItem])] {
        UpcomingFeed.groupedByDay(items).filter { $0.date >= selectedDay }
    }

    private var daysWithItems: Set<Date> {
        Set(items.map { Calendar.current.startOfDay(for: $0.dueDate) })
    }

    private var weekDays: [Date] {
        (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: weekStart) }
    }

    private var isCurrentWeek: Bool { weekStart <= Self.startOfWeek(today) }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    PopScreenHeader(subtitle: mode == "month" ? "Every date" : weekStart.formatted(.dateTime.month(.wide).year()),
                                    title: "Calendar") {
                        if mode == "list" { HStack(spacing: 0) {
                            Button { moveWeek(-1) } label: {
                                PopCircleIcon(systemImage: "chevron.left", dimmed: isCurrentWeek)
                            }
                            .buttonStyle(.plain)
                            .disabled(isCurrentWeek)
                            .accessibilityLabel("Previous week")
                            Button { moveWeek(1) } label: {
                                PopCircleIcon(systemImage: "chevron.right")
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Next week")
                        } }
                    }
                    modePicker
                    if mode == "month" {
                        MonthCalendarView(semesters: semesters, today: today) { editingEntry = $0 }
                    } else {
                        weekStrip
                        agenda
                    }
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
            .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
        }
        .tint(Theme.grape)
        .tracksToday($today)
        .onChange(of: today) { _, now in
            // Keep the selection from sliding into the past overnight.
            let start = Calendar.current.startOfDay(for: now)
            if selectedDay < start { selectedDay = start }
            if weekStart < Self.startOfWeek(now) { weekStart = Self.startOfWeek(now) }
        }
    }

    // MARK: - View mode

    private var modePicker: some View {
        HStack(spacing: 8) {
            ForEach([("list", "List", "list.bullet"), ("month", "Month", "calendar")], id: \.0) { id, title, icon in
                Button { withAnimation(.easeInOut(duration: 0.2)) { mode = id } } label: {
                    PopChip(title: title, systemImage: icon, isSelected: mode == id)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(mode == id ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Week strip

    private var weekStrip: some View {
        HStack(spacing: 6) {
            ForEach(weekDays, id: \.self) { day in
                dayCell(day)
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let cal = Calendar.current
        let selected = cal.isDate(day, inSameDayAs: selectedDay)
        let past = day < cal.startOfDay(for: today)
        let hasItems = daysWithItems.contains(day)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { selectedDay = day }
        } label: {
            VStack(spacing: 2) {
                Text(day.formatted(.dateTime.weekday(.abbreviated)))
                    .font(PopFont.make(size: 11, weight: .semibold))
                    .foregroundStyle(selected ? Theme.lemon : Theme.muted)
                Text(day.formatted(.dateTime.day()))
                    .font(PopFont.make(size: 17, weight: .heavy))
                    .foregroundStyle(selected ? Theme.lemon : Theme.ink)
                Circle()
                    .fill(hasItems ? (selected ? Theme.lemon : Theme.grape) : .clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(shape.fill(selected ? Theme.ink : Theme.white))
            .overlay(shape.strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
            .overlay(alignment: .top) {
                // Today gets a small lemon tab when it isn't the selected day.
                if cal.isDate(day, inSameDayAs: today) && !selected {
                    Capsule().fill(Theme.lemon).frame(width: 18, height: 4).offset(y: 3)
                }
            }
            .opacity(past ? 0.4 : 1)
        }
        .buttonStyle(.plain)
        .disabled(past)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(hasItems ? "Has assessments" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func moveWeek(_ delta: Int) {
        let cal = Calendar.current
        guard let next = cal.date(byAdding: .weekOfYear, value: delta, to: weekStart) else { return }
        let earliest = Self.startOfWeek(today)
        withAnimation(.easeInOut(duration: 0.2)) {
            weekStart = max(next, earliest)
            // Select the first day of the new week that isn't in the past.
            selectedDay = max(weekStart, cal.startOfDay(for: today))
        }
    }

    static func startOfWeek(_ date: Date) -> Date {
        let cal = Calendar.current
        return cal.dateInterval(of: .weekOfYear, for: date)?.start ?? cal.startOfDay(for: date)
    }

    // MARK: - Agenda

    @ViewBuilder
    private var agenda: some View {
        if items.isEmpty {
            PopCard {
                HStack(spacing: 12) {
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("All clear!").popText(.cardTitle)
                        Text("Nothing scheduled from today onwards. Past and graded assessments live on each course page.")
                            .popText(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
            }
        } else {
            if grouped.first.map({ !Calendar.current.isDate($0.date, inSameDayAs: selectedDay) }) ?? true {
                Text("Nothing due \(dayTitle(selectedDay, sentence: true)).")
                    .popText(.caption)
            }
            if grouped.isEmpty {
                Text("Nothing scheduled after this day.")
                    .popText(.caption)
            }
            ForEach(grouped, id: \.date) { group in
                VStack(alignment: .leading, spacing: 10) {
                    Text(dayTitle(group.date, sentence: false)).popText(.sectionTitle)
                    ForEach(group.items) { item in
                        Button { editingEntry = item.entry } label: {
                            AgendaCard(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// "Today · Tuesday 13 Oct", "Friday 16 Oct" (or "today" / "on Friday 16 Oct" in a sentence).
    private func dayTitle(_ date: Date, sentence: Bool) -> String {
        let cal = Calendar.current
        let full = date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
        if cal.isDateInToday(date)    { return sentence ? "today" : "Today · \(full)" }
        if cal.isDateInTomorrow(date) { return sentence ? "tomorrow" : "Tomorrow · \(full)" }
        return sentence ? "on \(full)" : full
    }
}

// MARK: - Agenda card

/// One upcoming item on its course's accent color, with a white status pill.
struct AgendaCard: View {
    let item: AssessmentItem

    private var index: Int { Theme.accentIndex(of: item.course) }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.element.label(for: item.entry))
                    .font(PopFont.make(size: 18, weight: .heavy))
                    .lineLimit(1)
                Text(courseLine)
                    .font(PopTextStyle.meta.font)
                    .lineLimit(1)
            }
            .foregroundStyle(Theme.onAccent(index))
            .frame(maxWidth: .infinity, alignment: .leading)
            PopStatusPill(status: item.entry.status)
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Theme.courseAccent(index)))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit score, status and date")
    }

    private var courseLine: String {
        let course = item.course
        if course.code.isEmpty || course.name.isEmpty { return course.displayCode }
        return "\(course.code) · \(course.name)"
    }
}
