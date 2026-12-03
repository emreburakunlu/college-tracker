import XCTest
import SwiftData
@testable import Tossel

final class GradeLogicTests: XCTestCase {

    // MARK: Helpers

    private func makeCourse(_ code: String = "TST100",
                            credit: Double = 3,
                            letter: String? = nil,
                            mode: ScoringMode = .weighted) -> Course {
        Course(code: code, name: "Test", credit: credit, letterGradeRaw: letter, scoringMode: mode)
    }

    @discardableResult
    private func addElement(_ category: GradeCategory, weight: Double, scores: [Double?],
                            to course: Course) -> GradeElement {
        let element = GradeElement(category: category, weight: weight)
        for (index, score) in scores.enumerated() {
            element.entries.append(GradeEntry(order: index, score: score))
        }
        course.elements.append(element)
        return element
    }

    override func setUp() {
        super.setUp()
        GradeScaleStore.shared.scale = GradeScale.letterAtoF.copy()
    }

    // MARK: Weighted courses

    func testCurrentAverageUsesOnlyGradedElements() {
        let course = makeCourse()
        addElement(.midterm, weight: 40, scores: [80], to: course)
        addElement(.final, weight: 60, scores: [nil], to: course)
        XCTAssertEqual(course.currentAverage ?? -1, 80, accuracy: 0.001)
    }

    func testProjectedGradeCountsUngradedAsZero() {
        let course = makeCourse()
        addElement(.midterm, weight: 40, scores: [80], to: course)
        addElement(.final, weight: 60, scores: [nil], to: course)
        XCTAssertEqual(course.projectedGrade ?? -1, 32, accuracy: 0.001)
    }

    func testNoGradesGivesNoAverage() {
        let course = makeCourse()
        addElement(.final, weight: 100, scores: [nil], to: course)
        XCTAssertNil(course.currentAverage)
        XCTAssertNil(course.projectedGrade)
    }

    func testWeightsAreCompleteOnlyAtOneHundred() {
        let course = makeCourse()
        addElement(.midterm, weight: 40, scores: [nil], to: course)
        XCTAssertFalse(course.weightsAreComplete)
        addElement(.final, weight: 60, scores: [nil], to: course)
        XCTAssertTrue(course.weightsAreComplete)
    }

    // MARK: Rules

    func testDropLowestKeepsTheBestEntries() {
        let course = makeCourse()
        let quizzes = addElement(.quiz, weight: 100, scores: [50, 90, 70, 100], to: course)
        quizzes.dropLowest = 1
        XCTAssertEqual(quizzes.average ?? -1, 86.667, accuracy: 0.001)
        XCTAssertEqual(quizzes.droppedEntries.count, 1)
        XCTAssertEqual(quizzes.droppedEntries.first?.score, 50)
    }

    func testItemizedEntriesAreWeightedByTheirOwnPercentage() {
        let course = makeCourse()
        let homework = GradeElement(category: .homework, weight: 20)
        let a = GradeEntry(order: 0, score: 100); a.weight = 5
        let b = GradeEntry(order: 1, score: 50);  b.weight = 15
        homework.entries = [a, b]
        course.elements.append(homework)
        XCTAssertEqual(homework.average ?? -1, 62.5, accuracy: 0.001)
    }

    func testBonusElementIsAddedAndCappedAtOneHundred() {
        let course = makeCourse()
        addElement(.final, weight: 100, scores: [98], to: course)
        let bonus = addElement(.quiz, weight: 5, scores: [100], to: course)
        bonus.isBonus = true
        XCTAssertEqual(course.currentAverage ?? -1, 100, accuracy: 0.001)
    }

    func testMinimumScoreFlagsElementsBelowIt() {
        let course = makeCourse()
        let final = addElement(.final, weight: 100, scores: [35], to: course)
        final.minimumScore = 40
        XCTAssertTrue(final.isBelowMinimum)
    }

    // MARK: Direct-sum courses

    func testDirectSumAddsPointsAsIs() {
        let course = makeCourse(mode: .directSum)
        addElement(.midterm, weight: 0, scores: [30, 25], to: course)
        addElement(.final, weight: 0, scores: [20], to: course)
        XCTAssertEqual(course.currentAverage ?? -1, 75, accuracy: 0.001)
    }

    // MARK: Final calculator

    func testNeededScoreOnTheFinal() {
        let needed = FinalCalculator.needed(target: 70, earned: 43.8, remainingWeight: 40)
        XCTAssertEqual(needed, 65.5, accuracy: 0.001)
    }

    func testOutcomeCoversReachableSecuredAndOutOfReach() {
        let element = GradeElement(category: .final, weight: 40)
        func standing(earned: Double) -> FinalCalculator.Standing {
            .init(earned: earned, remainingWeight: 40, remaining: [element])
        }
        XCTAssertEqual(FinalCalculator.outcome(target: 70, standing: standing(earned: 43.8)),
                       .needs(65.5))
        XCTAssertEqual(FinalCalculator.outcome(target: 70, standing: standing(earned: 75)),
                       .alreadyThere)
        guard case .outOfReach = FinalCalculator.outcome(target: 90, standing: standing(earned: 30)) else {
            return XCTFail("Expected outOfReach")
        }
    }

    func testStandingIsNilForDirectSumCourses() {
        XCTAssertNil(FinalCalculator.standing(for: makeCourse(mode: .directSum)))
    }

    // MARK: GPA

    @MainActor
    func testSemesterAndCumulativeGPAAreCreditWeighted() throws {
        let container = try ModelContainer(
            for: Semester.self, Course.self, GradeElement.self, GradeEntry.self, UserProfile.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext

        let first = Semester(name: "Fall", order: 0)
        let second = Semester(name: "Spring", order: 1)
        [first, second].forEach(context.insert)

        let a = makeCourse("A1", credit: 4, letter: "A")   // 4.0
        let b = makeCourse("B1", credit: 2, letter: "C")   // 2.0
        let ungraded = makeCourse("U1", credit: 6)         // not counted
        first.courses = [a, b, ungraded]
        let c = makeCourse("C1", credit: 3, letter: "B")   // 3.0
        second.courses = [c]

        XCTAssertEqual(first.gpa ?? -1, (4.0 * 4 + 2.0 * 2) / 6, accuracy: 0.001)
        XCTAssertEqual(first.gradedCredits, 6)
        XCTAssertEqual(GPACalculator.cumulative([first, second]) ?? -1,
                       (4.0 * 4 + 2.0 * 2 + 3.0 * 3) / 9, accuracy: 0.001)
    }

    func testLetterNotOnTheScaleIsLeftOutOfTheGPA() {
        let course = makeCourse(letter: "AA")
        XCTAssertFalse(course.countsTowardGPA)
        XCTAssertNil(course.gpaPoints)
    }

    func testBadgeLinesSplitLettersFromNumber() {
        XCTAssertEqual(makeCourse("MATH216").badgeLines, ["MATH", "216"])
        XCTAssertEqual(makeCourse("Calculus").badgeLines, ["Calculus"])
    }
}

final class GradeScaleTests: XCTestCase {

    func testPresetsHaveGradesAndATopOfScale() {
        for preset in GradeScale.presets {
            XCTAssertFalse(preset.grades.isEmpty, preset.name)
            XCTAssertGreaterThan(preset.maxPoints, 0, preset.name)
        }
    }

    func testPlusMinusPresetsDifferOnTheTopGrade() {
        XCTAssertEqual(GradeScale.plusMinus.grade(for: "A+")?.points, 4.0)
        XCTAssertEqual(GradeScale.plusMinus43.grade(for: "A+")?.points, 4.3)
    }

    func testScaleSurvivesAJSONRoundTrip() throws {
        let data = try JSONEncoder().encode(GradeScale.letterAAtoFF)
        let decoded = try JSONDecoder().decode(GradeScale.self, from: data)
        XCTAssertEqual(decoded, GradeScale.letterAAtoFF)
    }
}
