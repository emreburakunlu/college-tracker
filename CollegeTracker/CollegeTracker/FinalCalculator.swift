//
//  FinalCalculator.swift
//  CollegeTracker
//
//  "What do I need on the final?" — the score needed on everything still
//  ungraded to reach a target average. Weighted courses only.
//
//      needed = (target − earned) / (remainingWeight / 100)
//
//  `earned` is Σ elementAverage × weight / 100 over graded elements (the
//  existing `projectedGrade`, bonus included), and `remainingWeight` is the
//  share still open: elements with no graded entry yet, plus the ungraded
//  items of elements whose entries carry their own weights. Bonus elements
//  never count as remaining. Pass minimums on what's left are reported too.
//

import Foundation

enum FinalCalculator {

    struct Standing {
        /// Points already banked out of 100.
        let earned: Double
        /// Combined weight (%) of elements with nothing graded yet.
        let remainingWeight: Double
        /// Those elements, in display order.
        let remaining: [GradeElement]

        /// Remaining elements with a pass minimum the needed score doesn't
        /// already cover ("Final ≥ 40").
        func minimumsAbove(_ needed: Double) -> [(element: GradeElement, minimum: Double)] {
            remaining.compactMap { el in
                guard let m = el.minimumScore, m > 0, m > needed else { return nil }
                return (el, m)
            }
        }
    }

    enum Outcome: Equatable {
        /// The target is reachable with this average on what's left.
        case needs(Double)
        /// The target is already secured even with zeros on what's left.
        case alreadyThere
        /// Even 100 on what's left would not reach it; carries the score needed.
        case outOfReach(Double)
    }

    /// nil for direct-sum courses and for courses with nothing left to grade.
    static func standing(for course: Course) -> Standing? {
        guard !course.usesDirectSum else { return nil }
        let remaining = course.sortedElements.filter { !$0.bonus && $0.ungradedWeight > 0 }
        let remainingWeight = remaining.reduce(0) { $0 + $1.ungradedWeight }
        guard remainingWeight > 0 else { return nil }
        return Standing(earned: course.projectedGrade ?? 0,
                        remainingWeight: remainingWeight,
                        remaining: remaining)
    }

    static func needed(target: Double, earned: Double, remainingWeight: Double) -> Double {
        (target - earned) / (remainingWeight / 100)
    }

    static func outcome(target: Double, standing: Standing) -> Outcome {
        let value = needed(target: target, earned: standing.earned,
                           remainingWeight: standing.remainingWeight)
        if value <= 0 { return .alreadyThere }
        if value > 100 { return .outOfReach(value) }
        return .needs(value)
    }
}
