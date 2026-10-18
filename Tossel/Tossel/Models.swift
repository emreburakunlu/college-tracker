//
//  Models.swift
//  Tossel
//
//  SwiftData models for the college GPA / grade tracker.
//
//  Hierarchy:  Semester → Course → GradeElement → GradeEntry
//
//  A GradeElement is one of the 5 standard assessment types (Final, Midterm,
//  Quiz, Homework, Lab) or a custom one ("Term Project") that a course can
//  have any number of. Each element carries a single weight (% of the
//  course) and can hold one or more dated GradeEntry instances
//  (e.g. Midterm 1, Midterm 2). The element's score is the average of its
//  graded entries, multiplied by the element weight.
//
//  Optional grading rules (all nil = the plain behaviour above):
//    • GradeElement.dropLowest — the lowest N entries don't count ("best 3 of 4").
//    • GradeEntry.weight — entries carry their own % ("HW1 5%, HW2 15%").
//    • GradeElement.minimumScore — a pass requirement ("final ≥ 40").
//    • GradeElement.isBonus — extra credit on top of the 100%.
//  Every new property is optional so existing stores migrate automatically.
//

import Foundation
import SwiftData

// MARK: - Enums

/// The five fixed assessment element types.
enum GradeCategory: String, Codable, CaseIterable, Identifiable {
    case final    = "Final"
    case midterm  = "Midterm"
    case quiz     = "Quiz"
    case homework = "Homework"
    case lab      = "Lab"
    /// Named by the element's `customName`; a course can have several.
    case custom   = "Custom"

    /// The five built-in types (everything except `.custom`).
    static var standard: [GradeCategory] { allCases.filter { $0 != .custom } }

    var id: String { rawValue }

    /// Canonical display order.
    var order: Int {
        switch self {
        case .final: return 0
        case .midterm: return 1
        case .quiz: return 2
        case .homework: return 3
        case .lab: return 4
        case .custom: return 5
        }
    }

    var systemImage: String {
        switch self {
        case .final:    return "graduationcap"
        case .midterm:  return "doc.text"
        case .quiz:     return "questionmark.circle"
        case .homework: return "pencil.and.list.clipboard"
        case .lab:      return "flask"
        case .custom:   return "star"
        }
    }

    /// A sensible starting weight suggestion (user can override).
    var suggestedWeight: Double {
        switch self {
        case .final:    return 40
        case .midterm:  return 30
        case .quiz:     return 10
        case .homework: return 10
        case .lab:      return 10
        case .custom:   return 10
        }
    }
}

/// Study / progress status for an entry.
enum StudyStatus: String, Codable, CaseIterable, Identifiable {
    case notStarted = "Not Started"
    case studying   = "Studying"
    /// Handed in / sent; still waiting for the result.
    case submitted  = "Submitted"
    case done       = "Done"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .notStarted: return "circle"
        case .studying:   return "clock"
        case .submitted:  return "paperplane.fill"
        case .done:       return "checkmark.circle.fill"
        }
    }
}

/// How a course's overall score is computed from its elements.
///
/// Most courses use `weighted`: each element has a percentage weight and the
/// element's average is scaled by it. Some instructors instead hand out points
/// that already carry their own weight (e.g. Logic Design: HW out of 5, each
/// lab out of 4, final out of 45) — those courses use `directSum`, where every
/// score is simply added up.
enum ScoringMode: String, Codable, CaseIterable, Identifiable {
    case weighted  = "Weighted"
    case directSum = "Direct Sum"

    var id: String { rawValue }

    var explanation: String {
        switch self {
        case .weighted:
            return "Each element has a % weight. The element average is scaled by its weight and the weights should total 100%."
        case .directSum:
            return "Every score is added together as-is. Use this when the instructor's points already include their weight (e.g. a final out of 45)."
        }
    }

    var systemImage: String {
        switch self {
        case .weighted:  return "percent"
        case .directSum: return "plus.forwardslash.minus"
        }
    }
}

/// İztech 4.0 letter-grade scale (manual entry).
enum LetterGrade: String, Codable, CaseIterable, Identifiable {
    case aa = "AA"
    case ba = "BA"
    case bb = "BB"
    case cb = "CB"
    case cc = "CC"
    case dc = "DC"
    case dd = "DD"
    case fd = "FD"
    case ff = "FF"
    case na = "NA"
    /// Satisfactory — pass/fail courses (HIST, TURK). Carries no GPA points.
    case s  = "S"

    var id: String { rawValue }

    var points: Double {
        switch self {
        case .aa: return 4.0
        case .ba: return 3.5
        case .bb: return 3.0
        case .cb: return 2.5
        case .cc: return 2.0
        case .dc: return 1.5
        case .dd: return 1.0
        case .fd: return 0.5
        case .ff: return 0.0
        case .na: return 0.0
        case .s:  return 0.0
        }
    }

    var isFailing: Bool {
        switch self {
        case .ff, .fd, .na: return true
        default: return false
        }
    }

    /// Pass/fail grades are recorded but never averaged into the GPA.
    var isPassFail: Bool { self == .s }
}

// MARK: - Models

@Model
final class Semester {
    var name: String
    var order: Int
    var isActive: Bool?
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Course.semester)
    var courses: [Course]

    init(name: String, order: Int) {
        self.name = name
        self.order = order
        self.isActive = false
        self.createdAt = .now
        self.courses = []
    }
}

@Model
final class Course {
    var code: String
    var name: String
    var credit: Double
    var instructor: String
    /// Manually entered letter grade (raw value of `LetterGrade`); nil = not graded yet.
    var letterGradeRaw: String?
    /// Raw value of `ScoringMode`; nil = `.weighted` (the default for older data).
    var scoringModeRaw: String?
    /// The average wanted in this course ("what do I need on the final?"); nil = the default 70.
    var targetAverage: Double?
    var createdAt: Date

    var semester: Semester?

    @Relationship(deleteRule: .cascade, inverse: \GradeElement.course)
    var elements: [GradeElement]

    init(code: String,
         name: String,
         credit: Double,
         instructor: String = "",
         letterGradeRaw: String? = nil,
         scoringMode: ScoringMode = .weighted) {
        self.code = code
        self.name = name
        self.credit = credit
        self.instructor = instructor
        self.letterGradeRaw = letterGradeRaw
        self.scoringModeRaw = scoringMode.rawValue
        self.createdAt = .now
        self.elements = []
    }
}

@Model
final class GradeElement {
    var categoryRaw: String
    /// Percentage weight of this element in the course (e.g. 30 for 30%).
    var weight: Double
    var createdAt: Date
    /// Display name for a `.custom` element ("Term Project"); nil for standard ones.
    var customName: String?
    /// SF Symbol for a `.custom` element; nil = the category's icon.
    var customIcon: String?
    /// How many of the lowest graded entries don't count; nil/0 = all count.
    var dropLowest: Int?
    /// Minimum average (out of 100, or points for direct-sum) needed to pass; nil = none.
    var minimumScore: Double?
    /// Extra credit: its points are added on top and its weight isn't part of the 100%.
    var isBonus: Bool?

    var course: Course?

    @Relationship(deleteRule: .cascade, inverse: \GradeEntry.element)
    var entries: [GradeEntry]

    init(category: GradeCategory, weight: Double) {
        self.categoryRaw = category.rawValue
        self.weight = weight
        self.createdAt = .now
        self.entries = []
    }
}

@Model
final class GradeEntry {
    /// Position within the element (0-based) — used for "Midterm 1", "Midterm 2".
    var order: Int
    var dueDate: Date?
    /// Obtained score out of 100; nil = not graded yet.
    var score: Double?
    var statusRaw: String
    var createdAt: Date
    /// User-overridden display name (e.g. renaming "Midterm 2" to "Final Project").
    /// nil = fall back to the element's auto-generated label.
    var customLabel: String?
    /// This entry's own % of the course ("HW2 is 15%"); nil = entries share the
    /// element's weight equally.
    var weight: Double?

    var element: GradeElement?

    init(order: Int,
         dueDate: Date? = nil,
         score: Double? = nil,
         status: StudyStatus = .notStarted,
         customLabel: String? = nil) {
        self.order = order
        self.dueDate = dueDate
        self.score = score
        self.statusRaw = status.rawValue
        self.createdAt = .now
        self.customLabel = customLabel
    }
}
