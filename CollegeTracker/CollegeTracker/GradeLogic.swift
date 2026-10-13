//
//  GradeLogic.swift
//  CollegeTracker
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

    /// Label for an entry, e.g. "Midterm" or "Midterm 2" when there are several.
    /// Honors a user-set `customLabel` on the entry, if present.
    func label(for entry: GradeEntry) -> String {
        if let custom = entry.customLabel, !custom.isEmpty { return custom }
        if entries.count <= 1 { return category.rawValue }
        let idx = sortedEntries.firstIndex(where: { $0.persistentModelID == entry.persistentModelID }) ?? entry.order
        return "\(category.rawValue) \(idx + 1)"
    }

    var hasGradedEntry: Bool {
        entries.contains(where: \.isGraded)
    }

    /// Average score over graded entries (nil if none graded).
    var average: Double? {
        let graded = entries.filter(\.isGraded)
        guard !graded.isEmpty else { return nil }
        return graded.reduce(0.0) { $0 + ($1.score ?? 0) } / Double(graded.count)
    }

    /// Sum of every graded entry (nil if none graded) — used by `.directSum` courses.
    var total: Double? {
        let graded = entries.filter(\.isGraded)
        guard !graded.isEmpty else { return nil }
        return graded.reduce(0.0) { $0 + ($1.score ?? 0) }
    }

    /// The value shown for this element, respecting its course's scoring mode.
    var displayValue: Double? {
        (course?.scoringMode ?? .weighted) == .directSum ? total : average
    }
}

// MARK: - Course helpers

extension Course {
    var letterGrade: LetterGrade? {
        get { letterGradeRaw.flatMap { LetterGrade(rawValue: $0) } }
        set { letterGradeRaw = newValue?.rawValue }
    }

    var scoringMode: ScoringMode {
        get { scoringModeRaw.flatMap { ScoringMode(rawValue: $0) } ?? .weighted }
        set { scoringModeRaw = newValue.rawValue }
    }

    var usesDirectSum: Bool { scoringMode == .directSum }

    var sortedElements: [GradeElement] {
        elements.sorted { $0.category.order < $1.category.order }
    }

    /// Total number of dated/score-bearing entries across all elements.
    var entryCount: Int {
        elements.reduce(0) { $0 + $1.entries.count }
    }

    /// How many of those entries already have a score.
    var gradedEntryCount: Int {
        elements.reduce(0) { $0 + $1.entries.filter(\.isGraded).count }
    }

    /// Sum of every element's weight. Ideally 100. Meaningless in `.directSum`.
    var totalWeight: Double {
        elements.reduce(0) { $0 + $1.weight }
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
    var currentAverage: Double? {
        if usesDirectSum { return directTotal }
        let graded = elements.filter { $0.average != nil && $0.weight > 0 }
        let w = graded.reduce(0) { $0 + $1.weight }
        guard w > 0 else { return nil }
        let total = graded.reduce(0.0) { $0 + (($1.average ?? 0) * $1.weight) }
        return total / w
    }

    /// Projected grade assuming everything still ungraded contributes 0.
    var projectedGrade: Double? {
        if usesDirectSum { return directTotal }
        let graded = elements.filter { $0.average != nil }
        guard !graded.isEmpty else { return nil }
        return graded.reduce(0.0) { $0 + (($1.average ?? 0) * $1.weight / 100.0) }
    }

    var gpaPoints: Double? { letterGrade?.points }

    var countsTowardGPA: Bool {
        guard let letterGrade, !letterGrade.isPassFail else { return false }
        return credit > 0
    }

    var displayCode: String { code.isEmpty ? name : code }

    /// The course code split into its letter prefix and its number
    /// ("CENG218" → ["CENG", "218"]) so the whole code fits inside a square
    /// badge on two lines instead of being truncated to "CENG2".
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
        courses.sorted { $0.createdAt < $1.createdAt }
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
