//
//  DebugDemoStore.swift
//  Tossel
//
//  Debug builds only. Launch with `-demoStore YES` to run the app on a
//  throwaway in-memory store: the sample data, a named profile, and a
//  current "Fall 2026/27" semester with dated, ungraded items over the
//  coming weeks. Nothing touches the real on-device store, so the
//  Calendar, Coming up and the final calculator can be checked safely.
//
//  `-demoStore empty` instead adds an empty Fall 2026/27 semester, to see
//  the Semesters "current semester" prompt.
//

#if DEBUG
import Foundation
import SwiftData

enum DebugDemoStore {
    static var mode: String? { UserDefaults.standard.string(forKey: "demoStore") }
    static var isEnabled: Bool { mode != nil && mode != "NO" }

    static func makeContainer() throws -> ModelContainer {
        let container = try ModelContainer(
            for: Semester.self, Course.self, GradeElement.self, GradeEntry.self, UserProfile.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        MockDataSeeder.seed(context: context)

        let profile = UserProfile.current(in: context)
        profile.name = "Emre Burak Ünlü"
        profile.school = "İztech"
        profile.department = "Computer Engineering"
        profile.startYear = 2024

        let semesters = (try? context.fetch(FetchDescriptor<Semester>())) ?? []
        for s in semesters { s.isActive = false }
        let fall = Semester(name: "Fall 2026/27", order: (semesters.map(\.order).max() ?? 0) + 1)
        fall.isActive = true
        context.insert(fall)

        if mode != "empty" { addCourses(to: fall, context: context) }
        try? context.save()
        return container
    }

    private static func day(_ offset: Int) -> Date {
        Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: offset, to: .now)!)
    }

    private static func addCourses(to semester: Semester, context: ModelContext) {
        // A weighted course with the midterm graded and the final ahead.
        let algo = Course(code: "CENG315", name: "Algorithms", credit: 4, instructor: "Demo Instructor")
        algo.semester = semester
        context.insert(algo)
        add(algo, .midterm, 40, [GradeEntry(order: 0, dueDate: day(-10), score: 62, status: .done)], context)
        add(algo, .quiz, 20, [GradeEntry(order: 0, dueDate: day(-3), score: 80, status: .done),
                              GradeEntry(order: 1, dueDate: day(3), status: .studying)], context)
        add(algo, .final, 40, [GradeEntry(order: 0, dueDate: day(16))], context)

        let os = Course(code: "CENG322", name: "Operating Systems", credit: 3)
        os.semester = semester
        context.insert(os)
        add(os, .midterm, 35, [GradeEntry(order: 0, dueDate: day(3), status: .studying)], context)
        add(os, .homework, 15, [GradeEntry(order: 0, dueDate: day(6))], context)
        add(os, .final, 50, [GradeEntry(order: 0, dueDate: day(20))], context)

        // A direct-sum course.
        let lab = Course(code: "CENG311", name: "Computer Architecture", credit: 3, scoringMode: .directSum)
        lab.semester = semester
        context.insert(lab)
        add(lab, .lab, 30, [GradeEntry(order: 0, dueDate: day(-2), score: 4, status: .done),
                            GradeEntry(order: 1, dueDate: day(8))], context)
        add(lab, .final, 45, [GradeEntry(order: 0, dueDate: day(22))], context)

        // A project course whose deliverables exist but have no dates yet (calendar-screenshot test).
        let spm = Course(code: "CENG323", name: "Software Project Management", credit: 3)
        spm.semester = semester
        context.insert(spm)
        let deliverables = ["Project Charter Submission", "SRS Submission", "SRS Review Report Submission",
                            "Updated SRS Submission", "SPMP Submission", "SPMP Review Report Submission",
                            "Updated SPMP Submission"].enumerated().map { index, name -> GradeEntry in
            let entry = GradeEntry(order: index)
            entry.customLabel = name
            return entry
        }
        let project = add(spm, .custom, 60, deliverables, context)
        project.customName = "Project"
        add(spm, .final, 40, [GradeEntry(order: 0)], context)

        addRulesCourse(to: semester, context: context)
    }

    /// A course using every grading rule, to check how they look.
    private static func addRulesCourse(to semester: Semester, context: ModelContext) {
        let phys = Course(code: "PHYS122", name: "Electricity and Magnetism", credit: 4)
        phys.semester = semester
        context.insert(phys)
        let quiz = add(phys, .quiz, 10, [80, 55, 90, 70, nil].enumerated().map {
            GradeEntry(order: $0.offset, dueDate: day(-20 + $0.offset * 7), score: $0.element, status: $0.element == nil ? .notStarted : .done)
        }, context)
        quiz.dropLowest = 1
        let hw = add(phys, .homework, 30, [(85.0, 5.0), (70, 10), (nil, 15)].enumerated().map {
            let e = GradeEntry(order: $0.offset, dueDate: day(-14 + $0.offset * 14), score: $0.element.0, status: $0.element.0 == nil ? .notStarted : .done)
            e.weight = $0.element.1
            return e
        }, context)
        _ = hw
        let final = add(phys, .final, 40, [GradeEntry(order: 0, dueDate: day(-1), score: 35, status: .done)], context)
        final.minimumScore = 40
        let project = add(phys, .custom, 20, [GradeEntry(order: 0, dueDate: day(12))], context)
        project.customName = "Term Project"
        project.customIcon = "hammer"
        let bonus = add(phys, .custom, 5, [GradeEntry(order: 0, score: 100, status: .done)], context)
        bonus.customName = "Attendance"
        bonus.customIcon = "checklist"
        bonus.isBonus = true
    }

    @discardableResult
    private static func add(_ course: Course, _ category: GradeCategory, _ weight: Double,
                            _ entries: [GradeEntry], _ context: ModelContext) -> GradeElement {
        let element = GradeElement(category: category, weight: weight)
        context.insert(element)
        element.course = course
        for entry in entries {
            context.insert(entry)
            entry.element = element
        }
        return element
    }
}
#endif
