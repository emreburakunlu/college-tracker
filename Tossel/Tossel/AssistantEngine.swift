//
//  AssistantEngine.swift
//  Tossel
//
//  The assistant's non-AI half. The AI (or the quick pattern reader below)
//  turns a message into `AssistantCommand`s; this file matches them against
//  the real courses, elements and entries and turns them into concrete
//  `PlannedChange`s the person confirms. Nothing changes until `apply`,
//  and every applied change can be undone.
//
//  It only enters data — scores, letter grades, dates, statuses, elements,
//  weights, rules and new courses. It never deletes anything.
//

import Foundation
import SwiftData

// MARK: - Command (what was asked)

struct AssistantCommand {
    enum Kind: String {
        case logScore, setLetterGrade, setDate, setStatus, addElement, setWeight, setRule, createCourse
    }
    var kind: Kind
    var courseCode = ""
    var element = ""
    /// 1-based ("Midterm 2" → 2); 0 = not said.
    var number = 0
    var score: Double? = nil
    var weight: Double? = nil
    var date = ""
    var letter = ""
    var status = ""
    var dropLowest: Int? = nil
    var minimumScore: Double? = nil
    var isBonus = false
    var count = 0
    var courseName = ""
    var credits: Double? = nil
}

// MARK: - Planned change (what will happen)

struct PlannedChange: Identifiable {
    let id = UUID()
    var icon: String
    /// "CS210 · Midterm 2"
    var title: String
    /// "Score 85 (was empty)"
    var detail: String
    /// Makes the change; returns how to undo it.
    var apply: () -> (() -> Void)
}

/// Everything one message turns into.
struct AssistantPlan {
    var changes: [PlannedChange] = []
    /// A new course to review in the course form.
    var newCourse: SyllabusImport.CourseDraft? = nil
    /// Things that couldn't be matched, in plain words.
    var problems: [String] = []
}

// MARK: - Resolver

@MainActor
enum AssistantResolver {

    static func plan(_ commands: [AssistantCommand], courses: [Course], activeSemester: Semester?,
                     context: ModelContext, message: String = "") -> AssistantPlan {
        var plan = AssistantPlan()
        var missing: [String] = []

        // New courses first, so elements mentioned for them land in the draft.
        let newCodes = commands.filter { $0.kind == .createCourse }
            .map { SyllabusImport.normalizedCode($0.courseCode) }
            .filter { code in !code.isEmpty && course(code, in: courses, active: activeSemester) == nil }
        if let creation = commands.first(where: { $0.kind == .createCourse && newCodes.contains(SyllabusImport.normalizedCode($0.courseCode)) }) {
            let code = SyllabusImport.normalizedCode(creation.courseCode)
            let elementCommands = commands.filter {
                ($0.kind == .addElement || $0.kind == .setWeight || $0.kind == .setRule)
                    && SyllabusImport.normalizedCode($0.courseCode) == code
            }
            plan.newCourse = draftForNewCourse(creation, elements: elementCommands, message: message)
        }

        for command in commands where command.kind != .createCourse {
            let code = SyllabusImport.normalizedCode(command.courseCode)
            if newCodes.contains(code) { continue }   // already in the new-course draft
            guard let course = course(command.courseCode, in: courses, active: activeSemester) else {
                plan.problems.append(command.courseCode.isEmpty
                    ? "Which course is that for? Mention its code, e.g. CS210."
                    : "I couldn't find a course called \(command.courseCode.uppercased()).")
                continue
            }
            do {
                plan.changes += try changes(for: command, in: course, context: context)
            } catch let problem as Problem {
                if problem.isMissingValue { missing.append(problem.message) } else { plan.problems.append(problem.message) }
            } catch {}
        }
        if plan.changes.isEmpty && plan.newCourse == nil { plan.problems += missing }
        // The model sometimes repeats itself.
        var seen = Set<String>()
        plan.problems = plan.problems.filter { seen.insert($0).inserted }
        return plan
    }

    struct Problem: Error {
        let message: String
        /// "What score?" — dropped when other parts of the message worked.
        var isMissingValue = false
    }

    // MARK: Matching

    /// By code ("cs 210" → CS210), preferring the active semester when a
    /// course was retaken; then by a name fragment.
    static func course(_ text: String, in courses: [Course], active: Semester?) -> Course? {
        let code = SyllabusImport.normalizedCode(text)
        guard !code.isEmpty else { return nil }
        let byCode = courses.filter { SyllabusImport.normalizedCode($0.code) == code }
        if byCode.count > 1, let active,
           let inActive = byCode.first(where: { $0.semester?.persistentModelID == active.persistentModelID }) {
            return inActive
        }
        if let latest = byCode.max(by: { ($0.semester?.order ?? 0) < ($1.semester?.order ?? 0) }) { return latest }
        let folded = SyllabusImport.fold(text)
        guard folded.count >= 4 else { return nil }
        return courses.first { SyllabusImport.fold($0.name).contains(folded) }
    }

    private static let synonyms: [String: GradeCategory] = [
        "midterm": .midterm, "mt": .midterm, "vize": .midterm, "ara sinav": .midterm, "midterm exam": .midterm,
        "final": .final, "final exam": .final, "final sinavi": .final,
        "quiz": .quiz, "quizzes": .quiz, "kisa sinav": .quiz,
        "homework": .homework, "hw": .homework, "homeworks": .homework, "assignment": .homework,
        "assignments": .homework, "odev": .homework,
        "lab": .lab, "labs": .lab, "laboratory": .lab,
    ]

    static func category(for name: String) -> GradeCategory? {
        let n = SyllabusImport.fold(name).trimmingCharacters(in: .decimalDigits.union(.whitespaces))
        return synonyms[n]
    }

    static func element(_ name: String, in course: Course) -> GradeElement? {
        let n = SyllabusImport.fold(name).trimmingCharacters(in: .decimalDigits.union(.whitespaces))
        guard !n.isEmpty else { return nil }
        if let exact = course.elements.first(where: { SyllabusImport.fold($0.displayName) == n }) { return exact }
        if let cat = category(for: name), let match = course.elements.first(where: { $0.category == cat }) { return match }
        return course.elements.first {
            let d = SyllabusImport.fold($0.displayName)
            return d.contains(n) || n.contains(d)
        }
    }

    /// The entry a command points at: by number, or the only one, or (for a
    /// score) the next ungraded one.
    private static func entry(_ command: AssistantCommand, in element: GradeElement, forScore: Bool) throws -> GradeEntry? {
        let entries = element.sortedEntries
        if command.number > 0 {
            if command.number <= entries.count { return entries[command.number - 1] }
            return nil   // a new one, created by the caller
        }
        if entries.count == 1 { return entries[0] }
        if forScore, let next = entries.first(where: { !$0.isGraded }) { return next }
        throw Problem(message: "Which \(element.displayName) in \(element.course?.displayCode ?? "that course")? It has \(entries.count) — say e.g. \(element.displayName) 2.")
    }

    // MARK: Changes

    private static func changes(for c: AssistantCommand, in course: Course,
                                context: ModelContext) throws -> [PlannedChange] {
        switch c.kind {
        case .logScore:       return try scoreChange(c, course, context)
        case .setLetterGrade: return try [letterChange(c, course)]
        case .setDate:        return try dateChange(c, course, context)
        case .setStatus:      return try statusChange(c, course)
        case .addElement:     return try addElementChanges(c, course, context)
        case .setWeight:      return try weightChange(c, course)
        case .setRule:        return try ruleChanges(c, course)
        case .createCourse:   return []
        }
    }

    private static func requireElement(_ c: AssistantCommand, _ course: Course) throws -> GradeElement {
        if let el = element(c.element, in: course) { return el }
        let names = course.sortedElements.map(\.displayName).joined(separator: ", ")
        throw Problem(message: c.element.isEmpty
            ? "Which part of \(course.displayCode)? It has \(names.isEmpty ? "no elements yet" : names)."
            : "\(course.displayCode) has no “\(c.element)”. It has \(names.isEmpty ? "no elements yet" : names). You can say “add \(c.element) 20% to \(course.displayCode)”.")
    }

    private static func scoreChange(_ c: AssistantCommand, _ course: Course, _ context: ModelContext) throws -> [PlannedChange] {
        guard let score = c.score, score >= 0 else { throw Problem(message: "What score should I enter?", isMissingValue: true) }
        let ceiling = course.usesDirectSum ? 1000.0 : 100.0
        guard score <= ceiling else {
            throw Problem(message: "\(score.trimmedString) is more than \(ceiling.trimmedString) — scores in \(course.displayCode) are out of \(ceiling.trimmedString).")
        }
        let el = try requireElement(c, course)
        if let target = try entry(c, in: el, forScore: true) {
            let label = el.label(for: target)
            let before = target.score
            return [PlannedChange(
                icon: "checkmark.circle", title: "\(course.displayCode) · \(label)",
                detail: "Score \(score.trimmedString)" + (before.map { " (was \($0.trimmedString))" } ?? ""),
                apply: {
                    let oldStatus = target.status
                    target.score = score
                    target.status = .done
                    return { target.score = before; target.status = oldStatus }
                })]
        }
        // "Midterm 3" when there are two: add it.
        let number = c.number
        let name = "\(el.displayName) \(number)"
        return [PlannedChange(
            icon: "plus.circle", title: "\(course.displayCode) · \(name)",
            detail: "New entry with score \(score.trimmedString)",
            apply: {
                let new = GradeEntry(order: el.entries.count, score: score, status: .done)
                new.element = el
                context.insert(new)
                return { context.delete(new) }
            })]
    }

    private static func letterChange(_ c: AssistantCommand, _ course: Course) throws -> PlannedChange {
        guard let letter = LetterGrade(rawValue: c.letter.trimmingCharacters(in: .whitespaces)) else {
            let options = LetterGrade.allCases.map(\.rawValue).joined(separator: ", ")
            throw Problem(message: "“\(c.letter)” isn't on your grade scale. Use \(options).")
        }
        let before = course.letterGrade
        return PlannedChange(
            icon: "graduationcap", title: "\(course.displayCode) letter grade",
            detail: letter.rawValue + (before.map { " (was \($0.rawValue))" } ?? ""),
            apply: {
                course.letterGrade = letter
                return { course.letterGrade = before }
            })
    }

    private static func dateChange(_ c: AssistantCommand, _ course: Course, _ context: ModelContext) throws -> [PlannedChange] {
        guard let date = AssistantDates.parse(c.date) else {
            throw Problem(message: c.date.isEmpty ? "What date is it?" : "I couldn't read the date “\(c.date)”. Try e.g. 16 November or 16.11.2026.",
                          isMissingValue: c.date.isEmpty)
        }
        let el = try requireElement(c, course)
        let shown = date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
        if let target = try entry(c, in: el, forScore: false) {
            let before = target.dueDate
            return [PlannedChange(
                icon: "calendar", title: "\(course.displayCode) · \(el.label(for: target))",
                detail: "Date \(shown)" + (before.map { " (was \($0.formatted(.dateTime.day().month(.abbreviated))))" } ?? ""),
                apply: {
                    target.dueDate = date
                    return { target.dueDate = before }
                })]
        }
        return [PlannedChange(
            icon: "calendar.badge.plus", title: "\(course.displayCode) · \(el.displayName) \(c.number)",
            detail: "New entry on \(shown)",
            apply: {
                let new = GradeEntry(order: el.entries.count, dueDate: date)
                new.element = el
                context.insert(new)
                return { context.delete(new) }
            })]
    }

    private static func statusChange(_ c: AssistantCommand, _ course: Course) throws -> [PlannedChange] {
        let s = SyllabusImport.fold(c.status)
        let status: StudyStatus = s.contains("submit") || s.contains("turned in") || s.contains("handed in") ? .submitted
            : s.contains("done") || s.contains("finish") ? .done
            : s.contains("stud") ? .studying : .notStarted
        let el = try requireElement(c, course)
        guard let target = try entry(c, in: el, forScore: true) else {
            throw Problem(message: "\(course.displayCode) has no \(el.displayName) \(c.number).")
        }
        let before = target.status
        return [PlannedChange(
            icon: status.systemImage, title: "\(course.displayCode) · \(el.label(for: target))",
            detail: "\(status.rawValue) (was \(before.rawValue))",
            apply: {
                target.status = status
                return { target.status = before }
            })]
    }

    private static func addElementChanges(_ c: AssistantCommand, _ course: Course, _ context: ModelContext) throws -> [PlannedChange] {
        let name = c.element.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { throw Problem(message: "What should the new element be called?") }
        if element(name, in: course) != nil {
            // Already there: treat it as a weight / rule update.
            var updates: [PlannedChange] = []
            if c.weight != nil { updates += try weightChange(c, course) }
            if c.dropLowest != nil || c.minimumScore != nil || c.isBonus { updates += try ruleChanges(c, course) }
            if updates.isEmpty { throw Problem(message: "\(course.displayCode) already has \(name).") }
            return updates
        }
        let category = category(for: name)
            .flatMap { cat in course.elements.contains { $0.category == cat } ? nil : cat } ?? .custom
        let weight = max(c.weight ?? 0, 0)
        let count = max(c.count, 1)
        var rules: [String] = []
        if let drop = c.dropLowest, drop > 0, drop < count { rules.append("best \(count - drop) of \(count)") }
        if let m = c.minimumScore, m > 0 { rules.append("min \(m.trimmedString)") }
        if c.isBonus { rules.append("bonus") }
        let displayName = category == .custom ? name.capitalizedFirst : category.rawValue
        return [PlannedChange(
            icon: "plus.square", title: "\(course.displayCode) · new \(displayName)",
            detail: ([weight > 0 ? "\(weight.trimmedString)%" : "no weight yet", count > 1 ? "\(count) entries" : nil] + rules)
                .compactMap { $0 }.joined(separator: " · "),
            apply: {
                let el = GradeElement(category: category, weight: weight)
                if category == .custom { el.customName = displayName }
                if let drop = c.dropLowest, drop > 0, drop < count { el.dropLowest = drop }
                if let m = c.minimumScore, m > 0 { el.minimumScore = m }
                if c.isBonus { el.isBonus = true }
                el.course = course
                context.insert(el)
                for i in 0..<count {
                    let e = GradeEntry(order: i)
                    e.element = el
                    context.insert(e)
                }
                return { context.delete(el) }
            })]
    }

    private static func weightChange(_ c: AssistantCommand, _ course: Course) throws -> [PlannedChange] {
        guard let weight = c.weight, weight >= 0, weight <= 100 else { throw Problem(message: "What % should it be?", isMissingValue: true) }
        let el = try requireElement(c, course)
        // "HW2 is 15%": that entry's own %.
        if c.number > 0, c.number <= el.entries.count {
            let target = el.sortedEntries[c.number - 1]
            let before = target.weight
            let elementBefore = el.weight
            return [PlannedChange(
                icon: "percent", title: "\(course.displayCode) · \(el.label(for: target))",
                detail: "\(weight.trimmedString)% of the course" + (before.map { " (was \($0.trimmedString)%)" } ?? ""),
                apply: {
                    target.weight = weight
                    // An itemized element is worth the sum of its items.
                    if el.entries.allSatisfy({ ($0.weight ?? 0) > 0 }) {
                        el.weight = el.entries.reduce(0) { $0 + ($1.weight ?? 0) }
                    }
                    return { target.weight = before; el.weight = elementBefore }
                })]
        }
        let before = el.weight
        return [PlannedChange(
            icon: "percent", title: "\(course.displayCode) · \(el.displayName)",
            detail: "\(weight.trimmedString)% of the grade (was \(before.trimmedString)%)",
            apply: {
                el.weight = weight
                return { el.weight = before }
            })]
    }

    private static func ruleChanges(_ c: AssistantCommand, _ course: Course) throws -> [PlannedChange] {
        let el = try requireElement(c, course)
        var result: [PlannedChange] = []
        let title = "\(course.displayCode) · \(el.displayName)"
        if let drop = c.dropLowest, drop >= 0 {
            // "best 3 of 4" may also tell us how many there are.
            let count = max(c.count, el.entries.count)
            guard drop < max(count, 1) else {
                throw Problem(message: "\(el.displayName) has \(el.entries.count) entries, so \(drop) can't be dropped.")
            }
            let before = el.dropLowest
            let missing = max(count - el.entries.count, 0)
            result.append(PlannedChange(
                icon: "arrow.down.to.line", title: title,
                detail: drop == 0 ? "All count" : "Best \(count - drop) of \(count) count" + (missing > 0 ? " (adds \(missing) entr\(missing == 1 ? "y" : "ies"))" : ""),
                apply: {
                    var added: [GradeEntry] = []
                    for i in 0..<missing {
                        let e = GradeEntry(order: el.entries.count + i)
                        e.element = el
                        el.modelContext?.insert(e)
                        added.append(e)
                    }
                    el.dropLowest = drop > 0 ? drop : nil
                    return {
                        el.dropLowest = before
                        added.forEach { el.modelContext?.delete($0) }
                    }
                }))
        }
        if let m = c.minimumScore, m >= 0 {
            let before = el.minimumScore
            result.append(PlannedChange(
                icon: "exclamationmark.triangle", title: title,
                detail: m > 0 ? "At least \(m.trimmedString) needed to pass" : "No minimum",
                apply: {
                    el.minimumScore = m > 0 ? m : nil
                    return { el.minimumScore = before }
                }))
        }
        if c.isBonus && !el.bonus {
            result.append(PlannedChange(
                icon: "star", title: title, detail: "Bonus — added on top, outside the 100%",
                apply: {
                    el.isBonus = true
                    return { el.isBonus = nil }
                }))
        }
        if result.isEmpty { throw Problem(message: "What rule should \(el.displayName) in \(course.displayCode) have?", isMissingValue: true) }
        return result
    }

    // MARK: New course

    private static func draftForNewCourse(_ c: AssistantCommand, elements: [AssistantCommand],
                                          message: String) -> SyllabusImport.CourseDraft {
        // The model sometimes puts the whole breakdown in the course command;
        // read "midterm 30%, term project 30%" from the message itself then.
        let fromMessage = elements.isEmpty ? FallbackReader.read(message.replacingOccurrences(of: ",", with: "\n")
                                                                      .replacingOccurrences(of: ";", with: "\n")).components : []
        var raw = SyllabusImport.RawCourse(
            code: c.courseCode, name: c.courseName, instructor: "", credits: c.credits ?? 0, term: "",
            components: elements.map { e in
                let cat = category(for: e.element)
                let kind: SyllabusImport.ComponentKind
                switch cat {
                case .midterm: kind = .midtermExam
                case .final:   kind = .finalExam
                case .quiz:    kind = .quiz
                case .homework: kind = .homework
                case .lab:     kind = .lab
                default:       kind = SyllabusImport.fold(e.element).contains("project") ? .project
                    : SyllabusImport.fold(e.element).contains("present") ? .presentation : .other
                }
                return SyllabusImport.RawComponent(
                    name: e.element.capitalizedFirst, weight: e.weight ?? 0, kind: kind,
                    count: max(e.count, 1), dates: [], dropLowest: max(e.dropLowest ?? 0, 0),
                    minimumScore: max(e.minimumScore ?? 0, 0), isBonus: e.isBonus)
            })
        if raw.components.isEmpty { raw.components = fromMessage.map(cleanedComponent) }
        var draft = SyllabusImport.draft(from: raw, sourceText: "", sourceDescription: "the assistant", readByModel: true)
        // Dates and credits are simply not mentioned in a chat; don't nag about them.
        draft.notes.removeAll { $0.hasPrefix("No exact date") || $0.hasPrefix("Credits weren't") }
        return draft
    }
}

/// "add BIO301 Molecular Biology: midterm 30" → "midterm".
private func cleanedComponent(_ c: SyllabusImport.RawComponent) -> SyllabusImport.RawComponent {
    var c = c
    if let colon = c.name.lastIndex(of: ":") { c.name = String(c.name[c.name.index(after: colon)...]) }
    c.name = c.name.trimmingCharacters(in: .whitespaces.union(.punctuationCharacters))
    if let first = c.name.first { c.name = first.uppercased() + c.name.dropFirst() }
    c.kind = FallbackReader.kind(of: c.name)
    return c
}

// MARK: - Dates

enum AssistantDates {
    /// "16 November", "16.11.2026", "next Friday", "tomorrow" → start of that day.
    static func parse(_ text: String, now: Date = .now) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let exact = SyllabusImport.parseDate(trimmed) { return exact }
        let cal = Calendar.current
        let lower = trimmed.lowercased()
        if lower == "today" || lower == "bugün" { return cal.startOfDay(for: now) }
        if lower == "tomorrow" || lower == "yarın" { return cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) }
        // "16.11" / "16/11" → this academic year.
        if let m = trimmed.wholeMatch(of: #/(\d{1,2})[.\/](\d{1,2})/#), let d = Int(m.1), let mo = Int(m.2) {
            return upcoming(day: d, month: mo, now: now)
        }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue),
              let match = detector.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
              let date = match.date else { return nil }
        let start = cal.startOfDay(for: date)
        // "16 November" with no year: a date more than ~2 months back means next year.
        if !trimmed.contains(where: \.isNumber) || trimmed.range(of: #"\d{4}"#, options: .regularExpression) == nil,
           start < cal.date(byAdding: .month, value: -2, to: now)! {
            return cal.date(byAdding: .year, value: 1, to: start)
        }
        return start
    }

    private static func upcoming(day: Int, month: Int, now: Date) -> Date? {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year], from: now)
        comps.day = day
        comps.month = month
        guard let date = cal.date(from: comps) else { return nil }
        return date < cal.date(byAdding: .month, value: -2, to: now)! ? cal.date(byAdding: .year, value: 1, to: date) : date
    }
}

// MARK: - Quick reader (no model needed)

/// Understands the most common messages exactly and instantly:
///   "I got 85 on midterm 2 of cs210", "cs210 midterm 2: 85",
///   "BA in CS210", "CS210 final is on 14 January".
/// Anything else goes to the on-device model.
enum AssistantQuickReader {

    static func read(_ message: String) -> [AssistantCommand]? {
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let folded = SyllabusImport.fold(text)
        guard let code = courseCode(in: text) else { return nil }

        if let rules = rules(in: text, code: code) { return rules }

        // Anything describing structure is the model's job.
        let structural = ["%", "add ", "create", "credit", "worth", "weight", "best ", "at least", "minimum",
                          "bonus", "extra credit", "new course", "count"]
        if structural.contains(where: { folded.contains($0) }) { return nil }

        if let mention = elementMention(in: folded) {
            if folded.contains("studying") || folded.contains("calisiyorum") {
                return [AssistantCommand(kind: .setStatus, courseCode: code, element: mention.0, number: mention.1, status: "studying")]
            }
            if folded.contains("submitted") || folded.contains("turned in") || folded.contains("handed in") {
                return [AssistantCommand(kind: .setStatus, courseCode: code, element: mention.0, number: mention.1, status: "submitted")]
            }
            if folded.contains("finished") || folded.contains("done with") || folded.contains("took the") || folded.contains("i'm done") {
                return [AssistantCommand(kind: .setStatus, courseCode: code, element: mention.0, number: mention.1, status: "done")]
            }
        }

        // Letter grade: "BA in CS210", "got a B+ for cs 210"
        if !folded.contains("%"), let letter = AssistantLetters.find(in: text) {
            return [AssistantCommand(kind: .setLetterGrade, courseCode: code, letter: letter)]
        }

        guard let (elementName, number) = elementMention(in: folded) else { return nil }

        // Date: "... is on 14 January" / "... on 16.11.2026"
        if folded.contains(" on ") || folded.contains(" date") || folded.contains(" is at ") {
            if let range = text.range(of: #"(?i)\b(on|is)\s+(.+)$"#, options: .regularExpression) {
                let tail = String(text[range]).replacingOccurrences(of: #"(?i)^(on|is)\s+(on\s+)?"#, with: "", options: .regularExpression)
                if AssistantDates.parse(tail) != nil, !tail.contains("%") {
                    return [AssistantCommand(kind: .setDate, courseCode: code, element: elementName, number: number, date: tail)]
                }
            }
        }

        // Score: a number that isn't the course number, the entry number or a percentage.
        let numbers = text.matches(of: #/(\d{1,3}(?:[.,]\d{1,2})?)(\s*%|(?:st|nd|rd|th)\b)?/#).compactMap { m -> Double? in
            guard m.2 == nil, let v = Double(m.1.replacingOccurrences(of: ",", with: ".")) else { return nil }
            return v
        }
        let codeNumber = Double(code.filter(\.isNumber)) ?? -1
        let candidates = numbers.filter { $0 != codeNumber && !(number > 0 && $0 == Double(number)) }
        guard candidates.count == 1, let score = candidates.first, score <= 1000 else { return nil }
        return [AssistantCommand(kind: .logScore, courseCode: code, element: elementName, number: number, score: score)]
    }

    /// "best 3 of 4 quizzes" and "at least 40 on the final", in any combination.
    static func rules(in text: String, code: String) -> [AssistantCommand]? {
        let folded = SyllabusImport.fold(text)
        var commands: [AssistantCommand] = []
        if let (keep, all) = FallbackReader.bestOf(in: folded),
           let range = folded.range(of: #"best \d+ (of|out of) (the )?\d+"#, options: .regularExpression),
           let mention = elementMention(in: String(folded[range.upperBound...]).prefix(30).description)
                ?? elementMention(in: String(folded[..<range.lowerBound]).suffix(30).description) {
            commands.append(AssistantCommand(kind: .setRule, courseCode: code, element: mention.0,
                                             dropLowest: all - keep, count: all))
        }
        if let m = folded.firstMatch(of: #/(?:at least|minimum(?: of)?)\s+(\d{1,3})\s*(?:points?\s*)?(?:on|in|from|for)\s+(?:the\s+)?([a-z]+(?:\s\d)?)/#),
           let minimum = Double(m.1), let mention = elementMention(in: String(m.2)) {
            commands.append(AssistantCommand(kind: .setRule, courseCode: code, element: mention.0,
                                             number: mention.1, minimumScore: minimum))
        }
        return commands.isEmpty ? nil : commands
    }

    static func courseCode(in text: String) -> String? {
        // The first "letters + 3 digits" that isn't ordinary English: "I got 100 on lab 1 of chem210"
        // must not read "got 100" as a course.
        for m in text.matches(of: #/(?i)\b([a-z]{2,5})\s?(\d{3}[a-z]?)\b/#) {
            let letters = String(m.1).lowercased()
            if notCourseLetters.contains(letters) { continue }
            return letters.uppercased() + String(m.2).uppercased()
        }
        return nil
    }

    private static let notCourseLetters: Set<String> = [
        "got", "get", "gets", "had", "has", "was", "were", "for", "from", "with", "scored", "score", "points", "pts",
        "out", "over", "took", "take", "mark", "marks", "grade", "grades", "exam", "quiz", "lab", "labs", "hw",
        "mt", "final", "midterm", "homework", "worth", "is", "on", "in", "of", "at", "the", "and", "add", "set",
        "make", "made", "been", "have", "just", "only", "about", "around", "between", "into", "than", "that",
    ]

    /// "midterm 2" → ("midterm", 2); "final" → ("final", 0)
    static func elementMention(in folded: String) -> (String, Int)? {
        let words = ["midterm", "mt", "vize", "final", "quiz", "homework", "hw", "assignment", "odev", "lab"]
        // Earliest mention wins; plurals ("quizzes", "homeworks") count.
        var best: (String, Int, String.Index)?
        for w in words {
            guard let range = folded.range(of: #"\b\#(w)(?:zes|es|s)?\s*(\d{1,2})?\b"#, options: .regularExpression) else { continue }
            if let current = best, current.2 <= range.lowerBound { continue }
            let match = String(folded[range])
            let n = Int(match.filter(\.isNumber)) ?? 0
            best = (w, n, range.lowerBound)
        }
        if var best {
            // "first lab", "the 2nd midterm"
            if best.1 == 0 {
                let before = folded[..<best.2].trimmingCharacters(in: .whitespaces).split(separator: " ").last.map(String.init) ?? ""
                if let n = ordinals[before.trimmingCharacters(in: .punctuationCharacters)] { best.1 = n }
            }
            return (best.0, best.1)
        }
        return nil
    }

    private static let ordinals: [String: Int] = [
        "first": 1, "1st": 1, "second": 2, "2nd": 2, "third": 3, "3rd": 3, "fourth": 4, "4th": 4,
        "fifth": 5, "5th": 5, "sixth": 6, "6th": 6,
    ]
}

private extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}

// MARK: - Letter grades in a message

/// Finds a letter grade from the user's own scale in a message. Two-character
/// letters ("BA", "CC", "B+") are recognised anywhere; a single capital letter
/// ("B") only right after "got/get/received/earned (a/an)" or right before
/// "in/for", so the article "a" or a stray "I" is never read as a grade.
/// Letters that can be words too ("NA", "S", "P", "W") need that context as well.
enum AssistantLetters {
    static func find(in text: String) -> String? {
        let scale = LetterGrade.allCases
        // Longest first so "B+" wins over "B".
        let letters = scale.map(\.rawValue).filter { !$0.isEmpty }.sorted { $0.count > $1.count }
        let ambiguous = Set(scale.filter { $0.isPassFail || $0.rawValue.uppercased() == "NA" }.map(\.rawValue))
        let edgeBefore = #"(?<![A-Za-z0-9+\-])"#
        let edgeAfter = #"(?![A-Za-z0-9+\-])"#
        for letter in letters {
            let l = NSRegularExpression.escapedPattern(for: letter)
            var patterns = [
                #"(?i:\b(?:got|get|received|earned|gave me)\s+(?:an?\s+)?)"# + edgeBefore + "(" + l + ")" + edgeAfter,
                edgeBefore + "(" + l + ")" + #"\s+(?i:in|for)\b"#,
            ]
            if letter.count >= 2 && !ambiguous.contains(letter) {
                patterns.append(edgeBefore + "(" + l + ")" + edgeAfter)
            }
            for p in patterns {
                guard let re = try? NSRegularExpression(pattern: p),
                      let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                      let r = Range(m.range(at: 1), in: text) else { continue }
                return String(text[r])
            }
        }
        return nil
    }
}
