//
//  MonthCalendarView.swift
//  Tossel
//
//  The Calendar tab's second view: a month grid you scroll through, like the system Calendar.
//  Every dated entry (past and upcoming) shows as a chip in its course's colour; tapping a day
//  lists what is on it. The default view (week strip + agenda) is in CalendarView.swift.
//

import SwiftUI
import SwiftData

struct MonthCalendarView: View {
    let semesters: [Semester]
    let today: Date
    var onOpen: (GradeEntry) -> Void

    @State private var openDay: DaySelection?

    private let calendar = Calendar.current
    private let monthsAhead = 14
    private let maxChips = 3

    private struct DaySelection: Identifiable {
        let date: Date
        var id: Date { date }
    }

    /// Dated entries by day.
    private var itemsByDay: [Date: [AssessmentItem]] {
        var result: [Date: [AssessmentItem]] = [:]
        for semester in semesters {
            for course in semester.sortedCourses {
                for element in course.sortedElements {
                    for entry in element.sortedEntries {
                        guard let due = entry.dueDate else { continue }
                        let item = AssessmentItem(id: entry.persistentModelID, entry: entry, element: element,
                                                  course: course, semester: semester)
                        result[calendar.startOfDay(for: due), default: []].append(item)
                    }
                }
            }
        }
        for key in result.keys { result[key]?.sort { $0.dueDate < $1.dueDate } }
        return result
    }

    /// Week start dates from the week the current month begins in, `monthsAhead` months on.
    private var weeks: [Date] {
        guard let monthStart = calendar.dateInterval(of: .month, for: today)?.start,
              let firstWeek = calendar.dateInterval(of: .weekOfYear, for: monthStart)?.start,
              let end = calendar.date(byAdding: .month, value: monthsAhead, to: monthStart) else { return [] }
        var result: [Date] = []
        var week = firstWeek
        while week < end {
            result.append(week)
            guard let next = calendar.date(byAdding: .day, value: 7, to: week) else { break }
            week = next
        }
        return result
    }

    var body: some View {
        let byDay = itemsByDay
        VStack(spacing: 0) {
            weekdayHeader
            Divider().overlay(Theme.ink.opacity(0.15))
            LazyVStack(spacing: 0) {
                ForEach(weeks, id: \.self) { week in
                    weekBlock(week, byDay: byDay)
                }
            }
        }
        .sheet(item: $openDay) { selection in
            DayItemsSheet(date: selection.date, items: byDay[selection.date] ?? [], onOpen: { entry in
                openDay = nil
                // Let this sheet finish dismissing before the editor presents.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { onOpen(entry) }
            })
            .presentationDetents([.medium, .large])
        }
    }

    private var weekdayHeader: some View {
        let first = calendar.firstWeekday - 1
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Text(symbols[(first + i) % 7])
                    .font(PopFont.make(size: 12, weight: .heavy))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private func weekBlock(_ week: Date, byDay: [Date: [AssessmentItem]]) -> some View {
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: week) }
        VStack(spacing: 0) {
            // A month's label sits above the week that contains its 1st.
            if let first = days.first(where: { calendar.component(.day, from: $0) == 1 }) ?? (week == weeks.first ? days.first : nil) {
                Text(first.formatted(.dateTime.month(.wide).year()))
                    .font(PopFont.make(size: 22, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 18).padding(.bottom, 6)
            }
            HStack(alignment: .top, spacing: 0) {
                ForEach(days, id: \.self) { day in
                    dayCell(day, items: byDay[calendar.startOfDay(for: day)] ?? [])
                }
            }
            Divider().overlay(Theme.ink.opacity(0.12))
        }
    }

    private func dayCell(_ day: Date, items: [AssessmentItem]) -> some View {
        let isToday = calendar.isDate(day, inSameDayAs: today)
        let weekend = calendar.isDateInWeekend(day)
        let otherMonth = calendar.component(.month, from: day) != calendar.component(.month, from: weekAnchor(day))
        let shown = items.prefix(maxChips)
        return Button { openDay = DaySelection(date: calendar.startOfDay(for: day)) } label: {
            VStack(spacing: 3) {
                Text(day.formatted(.dateTime.day()))
                    .font(PopFont.make(size: 15, weight: .heavy))
                    .foregroundStyle(isToday ? Theme.ink : (weekend ? Theme.muted : Theme.ink))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(isToday ? Theme.lemon : .clear))
                    .overlay(Circle().strokeBorder(isToday ? Theme.ink : .clear, lineWidth: 2))
                ForEach(Array(shown), id: \.id) { item in chip(item) }
                if items.count > maxChips {
                    Text("+\(items.count - maxChips)")
                        .font(PopFont.make(size: 10, weight: .heavy))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .top)
            .opacity(otherMonth ? 0.45 : 1)
            .padding(.top, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(items.isEmpty ? "" : "\(items.count) item\(items.count == 1 ? "" : "s")")
    }

    /// The month this week is shown under: the one containing its last day.
    private func weekAnchor(_ day: Date) -> Date {
        let week = calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? day
        return calendar.date(byAdding: .day, value: 6, to: week) ?? day
    }

    private func chip(_ item: AssessmentItem) -> some View {
        let index = Theme.accentIndex(of: item.course)
        return Text(item.element.label(for: item.entry))
            .font(PopFont.make(size: 10, weight: .heavy))
            .foregroundStyle(Theme.onAccent(index))
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .allowsTightening(true)
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.courseAccent(index)))
            .opacity(item.entry.isGraded ? 0.55 : 1)
            .padding(.horizontal, 2)
    }
}

/// What is on one day, as the same cards the agenda uses.
private struct DayItemsSheet: View {
    let date: Date
    let items: [AssessmentItem]
    var onOpen: (GradeEntry) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .popText(.sectionTitle)
                    .padding(.top, 24)
                if items.isEmpty {
                    Text("Nothing on this day.").popText(.caption)
                }
                ForEach(items) { item in
                    Button { onOpen(item.entry) } label: { AgendaCard(item: item) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
        .background(Theme.paper.ignoresSafeArea())
    }
}
