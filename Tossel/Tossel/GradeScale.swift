//
//  GradeScale.swift
//  Tossel
//
//  The letter grades a student's university uses, with the GPA points each
//  one is worth. Chosen from a preset or edited freely in Settings → Grade
//  scale; saved in UserDefaults (it is a setting, not course data).
//
//  Courses store only the letter (`Course.letterGradeRaw`), so the GPA is
//  always worked out from the scale as it is now. A letter that is not on the
//  current scale is kept, shown in grey, and left out of the GPA.
//

import Foundation
import Observation

struct GradeScale: Codable, Equatable {
    /// Preset name, or "Custom" once edited.
    var name: String
    /// Best grades first.
    var grades: [Grade]

    struct Grade: Codable, Equatable, Hashable, Identifiable {
        var id = UUID()
        var letter: String
        var points: Double
        /// Lowest score (out of 100) for this letter, for the reference table; nil = not shown.
        var minScore: Double?
        var kind: Kind = .graded

        enum Kind: String, Codable, CaseIterable, Identifiable {
            /// Counts in the GPA.
            case graded
            /// Counts in the GPA, and means the course was failed.
            case failing
            /// Pass/fail, withdrawn and similar: recorded but never in the GPA.
            case noGPA

            var id: String { rawValue }
            var title: String {
                switch self {
                case .graded:  return "Pass"
                case .failing: return "Fail"
                case .noGPA:   return "No GPA"
                }
            }
        }
    }

    /// The top of the GPA scale (4.0, 4.3, …): the highest points any letter gives.
    var maxPoints: Double {
        let top = grades.filter { $0.kind != .noGPA }.map(\.points).max() ?? 0
        return top > 0 ? top : 4
    }

    func grade(for letter: String) -> Grade? {
        let key = letter.trimmingCharacters(in: .whitespaces)
        return grades.first { $0.letter == key }
            ?? grades.first { $0.letter.caseInsensitiveCompare(key) == .orderedSame }
    }

    /// Whether this scale is exactly one of the presets.
    var matchingPreset: GradeScale? {
        GradeScale.presets.first { $0.sameGrades(as: self) }
    }

    func sameGrades(as other: GradeScale) -> Bool {
        grades.count == other.grades.count && zip(grades, other.grades).allSatisfy {
            $0.letter == $1.letter && $0.points == $1.points && $0.minScore == $1.minScore && $0.kind == $1.kind
        }
    }

    // MARK: Presets

    static let letterAAtoFF = GradeScale(name: "AA–FF", grades: [
        .init(letter: "AA", points: 4.0, minScore: 90),
        .init(letter: "BA", points: 3.5, minScore: 85),
        .init(letter: "BB", points: 3.0, minScore: 75),
        .init(letter: "CB", points: 2.5, minScore: 65),
        .init(letter: "CC", points: 2.0, minScore: 60),
        .init(letter: "DC", points: 1.5, minScore: 55),
        .init(letter: "DD", points: 1.0, minScore: 50),
        .init(letter: "FD", points: 0.5, minScore: 40, kind: .failing),
        .init(letter: "FF", points: 0.0, minScore: 0, kind: .failing),
        .init(letter: "NA", points: 0.0, kind: .failing),
        .init(letter: "S",  points: 0.0, kind: .noGPA),
    ])

    static let letterAtoF = GradeScale(name: "A–F", grades: [
        .init(letter: "A", points: 4, minScore: 90),
        .init(letter: "B", points: 3, minScore: 80),
        .init(letter: "C", points: 2, minScore: 70),
        .init(letter: "D", points: 1, minScore: 60),
        .init(letter: "F", points: 0, minScore: 0, kind: .failing),
        .init(letter: "P", points: 0, kind: .noGPA),
        .init(letter: "W", points: 0, kind: .noGPA),
    ])

    static let plusMinus = plusMinusScale(name: "A+ to F (4.0)", aPlus: 4.0)
    static let plusMinus43 = plusMinusScale(name: "A+ to F (4.3)", aPlus: 4.3)

    private static func plusMinusScale(name: String, aPlus: Double) -> GradeScale {
        GradeScale(name: name, grades: [
            .init(letter: "A+", points: aPlus, minScore: 97),
            .init(letter: "A",  points: 4.0, minScore: 93),
            .init(letter: "A-", points: 3.7, minScore: 90),
            .init(letter: "B+", points: 3.3, minScore: 87),
            .init(letter: "B",  points: 3.0, minScore: 83),
            .init(letter: "B-", points: 2.7, minScore: 80),
            .init(letter: "C+", points: 2.3, minScore: 77),
            .init(letter: "C",  points: 2.0, minScore: 73),
            .init(letter: "C-", points: 1.7, minScore: 70),
            .init(letter: "D+", points: 1.3, minScore: 67),
            .init(letter: "D",  points: 1.0, minScore: 63),
            .init(letter: "D-", points: 0.7, minScore: 60),
            .init(letter: "F",  points: 0.0, minScore: 0, kind: .failing),
            .init(letter: "P",  points: 0, kind: .noGPA),
            .init(letter: "W",  points: 0, kind: .noGPA),
        ])
    }

    static let presets: [GradeScale] = [letterAtoF, plusMinus, plusMinus43, letterAAtoFF]

    /// A fresh copy (new ids) so editing never aliases a preset's rows.
    func copy(named newName: String? = nil) -> GradeScale {
        GradeScale(name: newName ?? name,
                   grades: grades.map { var g = $0; g.id = UUID(); return g })
    }
}

// MARK: - Store

/// The scale in use. Views that read it (directly or through a course's GPA)
/// update as soon as it changes.
@Observable
final class GradeScaleStore {
    static let shared = GradeScaleStore()

    private static let key = "gradeScale"

    var scale: GradeScale {
        didSet { save() }
    }

    private init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(GradeScale.self, from: data),
           !saved.grades.isEmpty {
            scale = saved
        } else {
            // Before scales were configurable everyone used AA–FF, so keep it
            // for anyone who already set the app up; new users start on A–F
            // and pick their own during onboarding.
            let existingUser = defaults.bool(forKey: "hasCompletedOnboarding")
            scale = (existingUser ? GradeScale.letterAAtoFF : GradeScale.letterAtoF).copy()
            save()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(scale) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}

// MARK: - Letter grade

/// One letter grade on the current scale, as courses see it.
struct LetterGrade: Hashable, Identifiable {
    let rawValue: String
    let points: Double
    let kind: Kind
    /// points / top of the scale, 0…1; drives the badge colour.
    let fraction: Double

    enum Kind: Hashable { case graded, failing, noGPA, notOnScale }

    var id: String { rawValue }

    /// Looks the letter up on the current scale; nil if it isn't on it.
    init?(rawValue: String) {
        let scale = GradeScaleStore.shared.scale
        guard let g = scale.grade(for: rawValue) else { return nil }
        self.init(g, max: scale.maxPoints)
    }

    init(_ g: GradeScale.Grade, max: Double) {
        rawValue = g.letter
        points = g.points
        switch g.kind {
        case .graded:  kind = .graded
        case .failing: kind = .failing
        case .noGPA:   kind = .noGPA
        }
        fraction = g.kind == .noGPA || max <= 0 ? 0 : min(Swift.max(g.points / max, 0), 1)
    }

    /// A stored letter that isn't on the current scale (the scale was changed later).
    private init(unknown raw: String) {
        rawValue = raw; points = 0; kind = .notOnScale; fraction = 0
    }

    /// The course's stored letter, whether or not it is on the current scale.
    static func stored(_ raw: String) -> LetterGrade {
        LetterGrade(rawValue: raw) ?? LetterGrade(unknown: raw)
    }

    /// Every letter on the current scale, best first.
    static var allCases: [LetterGrade] {
        let scale = GradeScaleStore.shared.scale
        return scale.grades.filter { !$0.letter.isEmpty }.map { LetterGrade($0, max: scale.maxPoints) }
    }

    /// The letter on the current scale nearest to a 4.0-scale value — used to
    /// put sample data on whatever scale the user picked. `nil` = pass/fail.
    static func closest(toFourPoint value: Double?) -> LetterGrade? {
        let all = allCases
        guard let value else { return all.first { $0.kind == .noGPA } }
        let counted = all.filter { $0.kind == .graded || $0.kind == .failing }
        let target = value / 4 * GradeScaleStore.shared.scale.maxPoints
        return counted.filter { $0.points <= target + 0.001 }.max { $0.points < $1.points }
            ?? counted.min { $0.points < $1.points }
    }

    var countsInGPA: Bool { kind == .graded || kind == .failing }
    var isPassFail: Bool { kind == .noGPA }
    var isFailing: Bool { kind == .failing }
    var isOnScale: Bool { kind != .notOnScale }
    var isTop: Bool { countsInGPA && points >= GradeScaleStore.shared.scale.maxPoints - 0.001 }
}
