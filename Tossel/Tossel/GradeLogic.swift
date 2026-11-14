//
//  GradeLogic.swift
//  Tossel
//
//  Computed helpers for grades and GPA. Kept out of the @Model classes
//  so SwiftData only persists stored properties.
//

import Foundation

// MARK: - GradeEntry helpers

extension GradeEntry {
    var status: StudyStatus {
        get { StudyStatus(rawValue: statusRaw) ?? .notStarted }
        set { statusRaw = newValue.rawValue }
    }

    var isGraded: Bool { score != nil }
}

// MARK: - GradeElement helpers

extension GradeElement {
    var category: GradeCategory {
        get { GradeCategory(rawValue: categoryRaw) ?? .homework }
        set { categoryRaw = newValue.rawValue }
    }

    var sortedEntries: [GradeEntry] {
        entries.sorted { $0.order < $1.order }
    }

    /// "Midterm", or the custom element's own name ("Term Project").
    var displayName: String {
        guard category == .custom else { return category.rawValue }
        let name = customName?.trimmingCharacters(in: .whitespaces) ?? ""
        return name.isEmpty ? "Custom" : name
    }

    var iconName: String { customIcon ?? category.systemImage }

    /// Label for an entry, e.g. "Midterm" or "Midterm 2" when there are several.
    /// Honors a user-set `customLabel` on the entry, if present.
    func label(for entry: GradeEntry) -> String {
        if let custom = entry.customLabel, !custom.isEmpty { return custom }
        if entries.count <= 1 { return displayName }
        let idx = sortedEntries.firstIndex(where: { $0.persistentModelID == entry.persistentModelID }) ?? entry.order
        return "\(displayName) \(idx + 1)"
    }

    var hasGradedEntry: Bool {
        entries.contains(where: \.isGraded)
    }

    // MARK: Rules

    var bonus: Bool { isBonus == true }

    /// Entries carry their own % weights instead of sharing the element's.
    var isItemized: Bool { entries.contains { ($0.weight ?? 0) > 0 } }

    var dropCount: Int { isItemized ? 0 : max(dropLowest ?? 0, 0) }

    /// Graded entries that count: with "drop lowest N", only the best
    /// (entries − N) graded scores so far.
    var countedEntries: [GradeEntry] {
        let graded = entries.filter(\.isGraded)
        guard dropCount > 0 else { return graded }
        let keep = max(entries.count - dropCount, 1)
        return Array(graded.sorted { ($0.score ?? 0) > ($1.score ?? 0) }.prefix(keep))
    }

    /// Graded entries currently not counting because of "drop lowest".
    var droppedEntries: [GradeEntry] {
        let counted = Set(countedEntries.map(\.persistentModelID))
        return entries.filter { $0.isGraded && !counted.contains($0.persistentModelID) }
    }

    /// Average over counted entries (nil if none graded). Itemized elements
    /// weight each entry by its own %.
    var average: Double? {
        let counted = countedEntries
        guard !counted.isEmpty else { return nil }
        if isItemized {
            let w = counted.reduce(0.0) { $0 + ($1.weight ?? 0) }
            guard w > 0 else { return nil }
            return counted.reduce(0.0) { $0 + ($1.score ?? 0) * ($1.weight ?? 0) } / w
        }
        return counted.reduce(0.0) { $0 + ($1.score ?? 0) } / Double(counted.count)
    }

    /// Sum of counted entries (nil if none graded) — used by `.directSum` courses.
    var total: Double? {
        let counted = countedEntries
        guard !counted.isEmpty else { return nil }
        return counted.reduce(0.0) { $0 + ($1.score ?? 0) }
    }

    /// The value shown for this element, respecting its course's scoring mode.
    var displayValue: Double? {
        (course?.scoringMode ?? .weighted) == .directSum ? total : average
    }

    /// Score points and the weight they cover, for a weighted course's
    /// current average. Itemized elements only cover their graded entries.
    var gradedContribution: (points: Double, weight: Double)? {
        if isItemized {
            let counted = countedEntries
            let w = counted.reduce(0.0) { $0 + ($1.weight ?? 0) }
            guard w > 0 else { return nil }
            return (counted.reduce(0.0) { $0 + ($1.score ?? 0) * ($1.weight ?? 0) }, w)
        }
        guard let avg = average, weight > 0 else { return nil }
        return (avg * weight, weight)
    }

    /// Course points earned so far with everything ungraded counting 0
    /// (nil if nothing graded).
    var earnedPoints: Double? {
        if isItemized {
            let counted = countedEntries
            guard !counted.isEmpty else { return nil }
            return counted.reduce(0.0) { $0 + ($1.score ?? 0) * ($1.weight ?? 0) } / 100
        }
        return average.map { $0 * weight / 100 }
    }

    /// The share of the course (%) still open in this element.
    var ungradedWeight: Double {
        if isItemized {
            return entries.filter { !$0.isGraded }.reduce(0) { $0 + ($1.weight ?? 0) }
        }
        return hasGradedEntry ? 0 : weight
    }

    /// Graded, but under the element's pass minimum.
    var isBelowMinimum: Bool {
        guard let minimum = minimumScore, minimum > 0, let value = displayValue else { return false }
        return value < minimum
    }
}

// MARK: - Course helpers

extension Course {
    var letterGrade: LetterGrade? {
        get { letterGradeRaw.map(LetterGrade.stored) }
        set { letterGradeRaw = newValue?.rawValue }
    }

    var scoringMode: ScoringMode {
        get { scoringModeRaw.flatMap { ScoringMode(rawValue: $0) } ?? .weighted }
        set { scoringModeRaw = newValue.rawValue }
    }

    var usesDirectSum: Bool { scoringMode == .directSum }

    var sortedElements: [GradeElement] {
        elements.sorted {
            $0.category.order != $1.category.order
                ? $0.category.order < $1.category.order
                : $0.createdAt < $1.createdAt
        }
    }

    /// Elements in the order they come up: by the date of each one's first entry, soonest first.
    /// Elements whose first entry has no date go last, in the usual order.
    var elementsByDate: [GradeElement] {
        let usual = sortedElements
        return usual.enumerated().sorted { a, b in
            let da = a.element.sortedEntries.first?.dueDate, db = b.element.sortedEntries.first?.dueDate
            switch (da, db) {
            case let (x?, y?): return x == y ? a.offset < b.offset : x < y
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return a.offset < b.offset
            }
        }.map(\.element)
    }

    /// Total number of dated/score-bearing entries across all elements.
    var entryCount: Int {
        elements.reduce(0) { $0 + $1.entries.count }
    }

    /// How many of those entries already have a score.
    var gradedEntryCount: Int {
        elements.reduce(0) { $0 + $1.entries.filter(\.isGraded).count }
    }

    /// Sum of every element's weight, bonus excluded. Ideally 100. Meaningless in `.directSum`.
    var totalWeight: Double {
        elements.filter { !$0.bonus }.reduce(0) { $0 + $1.weight }
    }

    /// Extra-credit points earned on top of the 100%.
    var bonusPoints: Double {
        elements.filter(\.bonus).compactMap(\.earnedPoints).reduce(0, +)
    }

    /// Elements whose pass minimum isn't met.
    var elementsBelowMinimum: [GradeElement] {
        sortedElements.filter(\.isBelowMinimum)
    }

    var weightsAreComplete: Bool {
        usesDirectSum || abs(totalWeight - 100) < 0.01
    }

    /// Every score added together, as `.directSum` courses are graded.
    var directTotal: Double? {
        let totals = elements.compactMap(\.total)
        guard !totals.isEmpty else { return nil }
        return totals.reduce(0, +)
    }

    /// Current standing.
    ///
    /// `.weighted` — weighted average over elements that already have a graded
    /// entry, normalized by their combined weight (out of 100).
    /// `.directSum` — the running point total.
    /// Bonus points are added on top, capped at 100.
    var currentAverage: Double? {
        if usesDirectSum { return directTotal }
        let parts = elements.filter { !$0.bonus }.compactMap(\.gradedContribution)
        let w = parts.reduce(0) { $0 + $1.weight }
        guard w > 0 else { return nil }
        let base = parts.reduce(0.0) { $0 + $1.points } / w
        return bonusPoints > 0 ? min(base + bonusPoints, 100) : base
    }

    /// Projected grade assuming everything still ungraded contributes 0.
    var projectedGrade: Double? {
        if usesDirectSum { return directTotal }
        let earned = elements.compactMap(\.earnedPoints)
        guard !earned.isEmpty else { return nil }
        let base = elements.filter { !$0.bonus }.compactMap(\.earnedPoints).reduce(0, +)
        return bonusPoints > 0 ? min(base + bonusPoints, 100) : base
    }

    var gpaPoints: Double? { letterGrade.flatMap { $0.countsInGPA ? $0.points : nil } }

    var countsTowardGPA: Bool {
        guard let letterGrade, letterGrade.countsInGPA else { return false }
        return credit > 0
    }

    var displayCode: String { code.isEmpty ? name : code }

    /// The course code split into its letter prefix and its number
    /// ("MATH216" → ["MATH", "216"]) so the whole code fits inside a square
    /// badge on two lines instead of being truncated to "MATH2".
    var badgeLines: [String] {
        let code = displayCode.trimmingCharacters(in: .whitespaces)
        guard !code.isEmpty else { return [] }
        let letters = code.prefix { $0.isLetter }
        let rest = code.dropFirst(letters.count).trimmingCharacters(in: .whitespaces)
        guard !letters.isEmpty, !rest.isEmpty else { return [code] }
        return [String(letters), rest]
    }
}

// MARK: - Semester helpers

extension Semester {
    var sortedCourses: [Course] {
        courses.sorted {
            let order = $0.code.localizedStandardCompare($1.code)
            return order == .orderedSame ? $0.createdAt < $1.createdAt : order == .orderedAscending
        }
    }

    var totalCredits: Double {
        courses.reduce(0) { $0 + $1.credit }
    }

    var gradedCredits: Double {
        courses.filter(\.countsTowardGPA).reduce(0) { $0 + $1.credit }
    }

    var gpa: Double? {
        let graded = courses.filter(\.countsTowardGPA)
        let credits = graded.reduce(0) { $0 + $1.credit }
        guard credits > 0 else { return nil }
        let weighted = graded.reduce(0.0) { $0 + (($1.gpaPoints ?? 0) * $1.credit) }
        return weighted / credits
    }
}

// MARK: - Cumulative GPA

enum GPACalculator {
    static func cumulative(_ semesters: [Semester]) -> Double? {
        let graded = semesters.flatMap { $0.courses }.filter(\.countsTowardGPA)
        let credits = graded.reduce(0) { $0 + $1.credit }
        guard credits > 0 else { return nil }
        let weighted = graded.reduce(0.0) { $0 + (($1.gpaPoints ?? 0) * $1.credit) }
        return weighted / credits
    }

    static func totalCredits(_ semesters: [Semester]) -> Double {
        semesters.flatMap { $0.courses }.reduce(0) { $0 + $1.credit }
    }

    static func gradedCredits(_ semesters: [Semester]) -> Double {
        semesters.flatMap { $0.courses }.filter(\.countsTowardGPA).reduce(0) { $0 + $1.credit }
    }
}

// MARK: - Formatting

extension Double {
    var gpaString: String { String(format: "%.2f", self) }
    var trimmedString: String {
        self == rounded() ? String(format: "%.0f", self) : String(format: "%.1f", self)
    }
}
