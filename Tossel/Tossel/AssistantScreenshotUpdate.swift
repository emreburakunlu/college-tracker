//
//  AssistantScreenshotUpdate.swift
//  Tossel
//
//  Screenshots / files sent to the assistant: read them on the device, work
//  out which course they are about, and compare what they say with what the
//  course has now. Differences become `PlannedChange`s (weights, dates,
//  rules, new elements, instructor, credits) the person approves; nothing is
//  saved before that. A screenshot of a course that isn't in the app opens
//  the new-course form instead.
//

import Foundation
import SwiftData

@MainActor
enum AssistantScreenshotUpdate {

    struct Outcome {
        var reply: String
        var plan: AssistantPlan
    }

    static func outcome(pages: [String], rowPages: [String], note: String, courses: [Course], active: Semester?,
                        context: ModelContext) async -> Outcome {
        let text = pages.joined(separator: "\n")
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10 else {
            return Outcome(reply: "I couldn't read any text in that. Try a clearer screenshot.", plan: AssistantPlan())
        }
        let schedule = ScheduleReader.rows(in: rowPages)
        let hasCalendar = schedule.count >= 3 && Set(schedule.map(\.date)).count >= 3
        let typed = AssistantQuickReader.courseCode(in: note) ?? AssistantQuickReader.courseCode(in: text)
        // A calendar for a course that's already here: just fill in its dates.
        if hasCalendar, let typed, AssistantResolver.course(typed, in: courses, active: active) != nil {
            return scheduleOutcome(schedule, text: text, note: note, courses: courses, active: active)
        }

        let result = await SyllabusAI.read(pages: pages)
        var draft = SyllabusImport.draft(from: result.raw, sourceText: result.sourceText,
                                         sourceDescription: pages.count == 1 ? "1 screenshot" : "\(pages.count) screenshots",
                                         readByModel: result.readByModel)

        // The course: a code typed in the note beats whatever the reader found in the picture.
        var course = typed.flatMap { AssistantResolver.course($0, in: courses, active: active) }
            ?? (draft.code.isEmpty ? nil : AssistantResolver.course(draft.code, in: courses, active: active))
        if let typed { draft.code = SyllabusImport.normalizedCode(typed) }

        // Dates the text reader couldn't pair up (tables) come from the calendar rows.
        var calendarNote = ""
        if hasCalendar, let note = ScheduleReader.improve(&draft, rows: schedule) { calendarNote = " " + note }

        guard let course else {
            if !draft.code.isEmpty && !draft.elements.isEmpty {
                var plan = AssistantPlan()
                plan.newCourse = draft
                return Outcome(reply: "\(draft.code) isn't in your courses yet. Here's what I read — check it and save.\(calendarNote)", plan: plan)
            }
            let reply = draft.code.isEmpty
                ? "I couldn't tell which course that is. Add its code to your message, e.g. “this is for CENG463”, and send it again."
                : "I found \(draft.code) but no grading information in it."
            return Outcome(reply: reply, plan: AssistantPlan())
        }

        let changes = diff(draft, against: course, context: context)
        var plan = AssistantPlan()
        plan.changes = changes
        let reply = changes.isEmpty
            ? "I read it as \(course.displayCode), and it matches what you already have — nothing to change."
            : "This looks like \(course.displayCode). \(changes.count == 1 ? "Here's the change:" : "Here are the changes:")"
        return Outcome(reply: reply, plan: plan)
    }

    // MARK: - Calendar screenshots

    /// A table of dates: fill the dates of entries the course already has.
    private static func scheduleOutcome(_ rows: [ScheduleReader.Row], text: String, note: String,
                                        courses: [Course], active: Semester?) -> Outcome {
        let typed = AssistantQuickReader.courseCode(in: note) ?? AssistantQuickReader.courseCode(in: text)
        guard let course = typed.flatMap({ AssistantResolver.course($0, in: courses, active: active) }) else {
            return Outcome(reply: "That looks like a calendar. Which course is it for? Add its code to your message, e.g. “enter these dates in CENG323”.",
                           plan: AssistantPlan())
        }
        let (matches, unmatched) = ScheduleReader.match(rows, to: course)
        var changes: [PlannedChange] = []
        for m in matches where !sameDay(m.row.date, m.entry.dueDate) {
            let target = m.entry, before = target.dueDate, date = m.row.date
            changes.append(PlannedChange(
                icon: "calendar", title: "\(course.displayCode) · \(m.element.label(for: target))",
                detail: "Date \(shown(date))" + (before.map { " (was \(shown($0)))" } ?? ""),
                apply: { target.dueDate = date; return { target.dueDate = before } }))
        }
        var plan = AssistantPlan()
        plan.changes = changes
        var reply: String
        if changes.isEmpty {
            reply = matches.isEmpty
                ? "I read \(rows.count) dated rows, but none of them match an entry in \(course.displayCode) by name."
                : "All \(matches.count) matching entries in \(course.displayCode) already have these dates."
        } else {
            reply = "I matched \(matches.count) of the \(rows.count) rows to entries in \(course.displayCode):"
        }
        if let fixed = matches.first(where: { $0.row.yearFixed }) {
            reply += "\nI read “\(fixed.row.milestone.replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression))” as \(shown(fixed.row.date)) — the table is in order, so its year looked mistyped."
        }
        let graded = unmatched.filter { $0.milestone.lowercased().contains("will be graded") }
        if !graded.isEmpty {
            let names = graded.prefix(4).map(\.milestone).map { $0.replacingOccurrences(of: #"\s*\(.*\)"#, with: "", options: .regularExpression) }
            reply += "\nNo entry found for: \(names.joined(separator: ", "))\(graded.count > 4 ? " and \(graded.count - 4) more" : "")."
        }
        return Outcome(reply: reply, plan: plan)
    }

    // MARK: - Diff

    private static func diff(_ d: SyllabusImport.CourseDraft, against course: Course,
                             context: ModelContext) -> [PlannedChange] {
        var changes: [PlannedChange] = []
        let code = course.displayCode

        if !d.instructor.isEmpty, SyllabusImport.fold(d.instructor) != SyllabusImport.fold(course.instructor) {
            let before = course.instructor
            changes.append(PlannedChange(
                icon: "person", title: "\(code) · instructor",
                detail: before.isEmpty ? d.instructor : "\(d.instructor) (was \(before))",
                apply: { course.instructor = d.instructor; return { course.instructor = before } }))
        }
        if let credits = d.credits, credits > 0, abs(credits - course.credit) > 0.001 {
            let before = course.credit
            changes.append(PlannedChange(
                icon: "graduationcap", title: "\(code) · credits",
                detail: "\(credits.trimmedString) (was \(before.trimmedString))",
                apply: { course.credit = credits; return { course.credit = before } }))
        }

        for el in d.elements {
            guard let existing = match(el, in: course) else {
                changes.append(newElement(el, in: course, context: context))
                continue
            }
            let name = existing.displayName
            let title = "\(code) · \(name)"

            if el.weight > 0, abs(el.weight - existing.weight) > 0.001 {
                let before = existing.weight
                changes.append(PlannedChange(
                    icon: "percent", title: title,
                    detail: "\(el.weight.trimmedString)% of the grade (was \(before.trimmedString)%)",
                    apply: { existing.weight = el.weight; return { existing.weight = before } }))
            }

            let sorted = existing.sortedEntries
            for (i, entryDraft) in el.entries.enumerated() {
                if i < sorted.count {
                    let target = sorted[i]
                    if let date = entryDraft.date, !sameDay(date, target.dueDate) {
                        let before = target.dueDate
                        changes.append(PlannedChange(
                            icon: "calendar", title: "\(code) · \(existing.label(for: target))",
                            detail: "Date \(shown(date))" + (before.map { " (was \(shown($0)))" } ?? ""),
                            apply: { target.dueDate = date; return { target.dueDate = before } }))
                    }
                    if let w = entryDraft.weight, w > 0, abs(w - (target.weight ?? 0)) > 0.001 {
                        let before = target.weight
                        changes.append(PlannedChange(
                            icon: "percent", title: "\(code) · \(existing.label(for: target))",
                            detail: "\(w.trimmedString)% of the course" + (before.map { " (was \($0.trimmedString)%)" } ?? ""),
                            apply: { target.weight = w; return { target.weight = before } }))
                    }
                } else if entryDraft.date != nil {
                    // Only entries the picture actually dates are added.
                    let order = i
                    changes.append(PlannedChange(
                        icon: "calendar.badge.plus", title: title,
                        detail: "New entry" + (entryDraft.label.map { " “\($0)”" } ?? "") + (entryDraft.date.map { " on \(shown($0))" } ?? ""),
                        apply: {
                            let new = GradeEntry(order: order, dueDate: entryDraft.date)
                            new.customLabel = entryDraft.label
                            new.weight = entryDraft.weight
                            new.element = existing
                            context.insert(new)
                            return { context.delete(new) }
                        }))
                }
            }

            if let drop = el.dropLowest, drop != (existing.dropLowest ?? 0) {
                let before = existing.dropLowest
                let total = max(existing.entries.count, el.entries.count)
                changes.append(PlannedChange(
                    icon: "arrow.down.to.line", title: title,
                    detail: drop == 0 ? "All count" : "Best \(max(total - drop, 1)) of \(max(total, 1)) count",
                    apply: { existing.dropLowest = drop > 0 ? drop : nil; return { existing.dropLowest = before } }))
            }
            if let m = el.minimumScore, m > 0, abs(m - (existing.minimumScore ?? 0)) > 0.001 {
                let before = existing.minimumScore
                changes.append(PlannedChange(
                    icon: "exclamationmark.triangle", title: title,
                    detail: "At least \(m.trimmedString) needed to pass",
                    apply: { existing.minimumScore = m; return { existing.minimumScore = before } }))
            }
            if el.isBonus == true, !existing.bonus {
                changes.append(PlannedChange(
                    icon: "star", title: title, detail: "Bonus — added on top, outside the 100%",
                    apply: { existing.isBonus = true; return { existing.isBonus = nil } }))
            }
        }
        return changes
    }

    private static func newElement(_ el: SyllabusImport.ElementDraft, in course: Course,
                                   context: ModelContext) -> PlannedChange {
        let name = el.category == .custom ? (el.customName ?? el.sourceName) : el.category.rawValue
        let count = max(el.entries.count, 1)
        var parts = [el.weight > 0 ? "\(el.weight.trimmedString)%" : "no weight yet"]
        if count > 1 { parts.append("\(count) entries") }
        if let drop = el.dropLowest, drop > 0 { parts.append("best \(max(count - drop, 1)) of \(count)") }
        return PlannedChange(
            icon: "plus.square", title: "\(course.displayCode) · new \(name)", detail: parts.joined(separator: " · "),
            apply: {
                let new = GradeElement(category: el.category, weight: el.weight)
                if el.category == .custom { new.customName = name; new.customIcon = el.customIcon }
                if let drop = el.dropLowest, drop > 0, drop < count { new.dropLowest = drop }
                if let m = el.minimumScore, m > 0 { new.minimumScore = m }
                if el.isBonus == true { new.isBonus = true }
                new.course = course
                context.insert(new)
                for i in 0..<count {
                    let e = GradeEntry(order: i, dueDate: i < el.entries.count ? el.entries[i].date : nil)
                    if i < el.entries.count {
                        e.customLabel = el.entries[i].label
                        e.weight = el.entries[i].weight
                    }
                    e.element = new
                    context.insert(e)
                }
                return { context.delete(new) }
            })
    }

    private static func match(_ el: SyllabusImport.ElementDraft, in course: Course) -> GradeElement? {
        if el.category == .custom {
            let wanted = SyllabusImport.fold(el.customName ?? el.sourceName)
            return course.elements.first { $0.category == .custom && SyllabusImport.fold($0.displayName) == wanted }
        }
        return course.elements.first { $0.category == el.category }
    }

    private static func sameDay(_ a: Date, _ b: Date?) -> Bool {
        guard let b else { return false }
        return Calendar.current.isDate(a, inSameDayAs: b)
    }

    private static func shown(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
    }
}
