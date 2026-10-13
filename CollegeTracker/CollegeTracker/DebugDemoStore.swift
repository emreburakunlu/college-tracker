//
//  DebugDemoStore.swift
//  CollegeTracker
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
    }

    private static func add(_ course: Course, _ category: GradeCategory, _ weight: Double,
                            _ entries: [GradeEntry], _ context: ModelContext) {
        let element = GradeElement(category: category, weight: weight)
        context.insert(element)
        element.course = course
        for entry in entries {
            context.insert(entry)
            entry.element = element
        }
    }
}
#endif
