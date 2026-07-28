//
//  MockDataSeeder.swift
//  CollegeTracker
//
//  Seeds the database with real Iztech CENG data pulled from Notion.
//  Call MockDataSeeder.seed(context:) once on first launch (when DB is empty).
//
//  All course data (code, name, instructor, credit, letter grade, entry counts)
//  is sourced directly from Notion — Semesters 1–4.
//
//  Hierarchy seeded:
//    Semester 1 — Fall 2024/25   (fully graded)
//    Semester 2 — Spring 2024/25 (fully graded)
//    Semester 3 — Fall 2025/26   (fully graded)
//    Semester 4 — Spring 2025/26 (active — finals week, grades pending)
//

import Foundation
import SwiftData

enum MockDataSeeder {

    // MARK: - Public entry point

    static func seed(context: ModelContext) {
        try? context.delete(model: GradeEntry.self)
        try? context.delete(model: GradeElement.self)
        try? context.delete(model: Course.self)
        try? context.delete(model: Semester.self)

        buildSemester1(context: context)
        buildSemester2(context: context)
        buildSemester3(context: context)
        buildSemester4(context: context)

        try? context.save()
    }

    // MARK: - Semester 1  (Fall 2024/25 — fully graded)
    // Courses: CENG111 (BB), PHYS121 (CC), ENG101 (AA),
    //          CENG113 (BA), CENG115 (BB), MATH141 (BB)

    private static func buildSemester1(context: ModelContext) {
        let s = Semester(name: "Fall 2024/25", order: 1)
        context.insert(s)

        // CENG111 — Introduction to Computer Engineering  → BB (3.0)
        // Instructor: Turgut Kalfaoğlu  |  3 credits
        // Elements: Homework×3, Midterm×1, Final×1
        let ceng111 = course("CENG111", "Introduction to Computer Engineering",
                             credit: 3, instructor: "Turgut Kalfaoğlu",
                             grade: .bb, context: context, semester: s)
        addElement(ceng111, .homework, weight: 30, entries: [
            gradeEntry(score: 85, daysAgo: 620),
            gradeEntry(score: 88, daysAgo: 590),
            gradeEntry(score: 82, daysAgo: 560)
        ])
        addElement(ceng111, .midterm, weight: 30, entries: [
            gradeEntry(score: 77, daysAgo: 575)
        ])
        addElement(ceng111, .final, weight: 40, entries: [
            gradeEntry(score: 79, daysAgo: 530)
        ])

        // PHYS121 — General Physics I  → CC (2.0)
        // Instructor: Evren Ataman  |  4 credits
        // Elements: Homework×2, Midterm×1, Final×1, Lab×8
        let phys121 = course("PHYS121", "General Physics I",
                             credit: 4, instructor: "Evren Ataman",
                             grade: .cc, context: context, semester: s)
        addElement(phys121, .homework, weight: 15, entries: [
            gradeEntry(score: 72, daysAgo: 615),
            gradeEntry(score: 75, daysAgo: 570)
        ])
        addElement(phys121, .midterm, weight: 25, entries: [
            gradeEntry(score: 62, daysAgo: 575)
        ])
        addElement(phys121, .final, weight: 35, entries: [
            gradeEntry(score: 58, daysAgo: 530)
        ])
        addElement(phys121, .lab, weight: 25, entries: [
            gradeEntry(score: 68, daysAgo: 620),
            gradeEntry(score: 70, daysAgo: 608),
            gradeEntry(score: 65, daysAgo: 596),
            gradeEntry(score: 72, daysAgo: 584),
            gradeEntry(score: 74, daysAgo: 572),
            gradeEntry(score: 71, daysAgo: 560),
            gradeEntry(score: 68, daysAgo: 548),
            gradeEntry(score: 70, daysAgo: 536)
        ])

        // ENG101 — Academic English I  → AA (4.0)
        // Instructor: Serhat Başar  |  3 credits
        // Elements: Homework×1, Midterm×3, Final×1
        let eng101 = course("ENG101", "Academic English I",
                            credit: 3, instructor: "Serhat Başar",
                            grade: .aa, context: context, semester: s)
        addElement(eng101, .homework, weight: 20, entries: [
            gradeEntry(score: 98, daysAgo: 610)
        ])
        addElement(eng101, .midterm, weight: 45, entries: [
            gradeEntry(score: 91, daysAgo: 600),
            gradeEntry(score: 93, daysAgo: 568),
            gradeEntry(score: 92, daysAgo: 545)
        ])
        addElement(eng101, .final, weight: 35, entries: [
            gradeEntry(score: 94, daysAgo: 530)
        ])

        // CENG113 — Programming for Engineers  → BA (3.5)
        // Instructor: Eren Uzyıldırım  |  4 credits
        // Elements: Homework×3, Quiz×9, Midterm×6, Final×1
        let ceng113 = course("CENG113", "Programming for Engineers",
                             credit: 4, instructor: "Eren Uzyıldırım",
                             grade: .ba, context: context, semester: s)
        addElement(ceng113, .homework, weight: 15, entries: [
            gradeEntry(score: 88, daysAgo: 618),
            gradeEntry(score: 85, daysAgo: 590),
            gradeEntry(score: 90, daysAgo: 562)
        ])
        addElement(ceng113, .quiz, weight: 20, entries: [
            gradeEntry(score: 80, daysAgo: 615),
            gradeEntry(score: 83, daysAgo: 605),
            gradeEntry(score: 78, daysAgo: 595),
            gradeEntry(score: 85, daysAgo: 585),
            gradeEntry(score: 82, daysAgo: 575),
            gradeEntry(score: 79, daysAgo: 565),
            gradeEntry(score: 84, daysAgo: 555),
            gradeEntry(score: 86, daysAgo: 545),
            gradeEntry(score: 81, daysAgo: 535)
        ])
        addElement(ceng113, .midterm, weight: 25, entries: [
            gradeEntry(score: 82, daysAgo: 608),
            gradeEntry(score: 78, daysAgo: 592),
            gradeEntry(score: 85, daysAgo: 576),
            gradeEntry(score: 80, daysAgo: 560),
            gradeEntry(score: 83, daysAgo: 548),
            gradeEntry(score: 86, daysAgo: 538)
        ])
        addElement(ceng113, .final, weight: 40, entries: [
            gradeEntry(score: 84, daysAgo: 530)
        ])

        // CENG115 — Introduction to Computer Science and Engineering  → BB (3.0)
        // Instructor: Yalın Baştanlar  |  3 credits
        // Elements: Homework×2, Quiz×5, Midterm×5, Final×1
        let ceng115 = course("CENG115", "Introduction to Computer Science and Engineering",
                             credit: 3, instructor: "Yalın Baştanlar",
                             grade: .bb, context: context, semester: s)
        addElement(ceng115, .homework, weight: 10, entries: [
            gradeEntry(score: 82, daysAgo: 614),
            gradeEntry(score: 78, daysAgo: 572)
        ])
        addElement(ceng115, .quiz, weight: 20, entries: [
            gradeEntry(score: 75, daysAgo: 610),
            gradeEntry(score: 72, daysAgo: 595),
            gradeEntry(score: 78, daysAgo: 579),
            gradeEntry(score: 74, daysAgo: 563),
            gradeEntry(score: 76, daysAgo: 547)
        ])
        addElement(ceng115, .midterm, weight: 30, entries: [
            gradeEntry(score: 79, daysAgo: 602),
            gradeEntry(score: 76, daysAgo: 585),
            gradeEntry(score: 80, daysAgo: 568),
            gradeEntry(score: 74, daysAgo: 551),
            gradeEntry(score: 77, daysAgo: 539)
        ])
        addElement(ceng115, .final, weight: 40, entries: [
            gradeEntry(score: 76, daysAgo: 530)
        ])

        // MATH141 — Calculus I  → BB (3.0)
        // Instructor: Barış Çiçek  |  4 credits
        // Elements: Midterm×4, Final×1
        let math141 = course("MATH141", "Calculus I",
                             credit: 4, instructor: "Barış Çiçek",
                             grade: .bb, context: context, semester: s)
        addElement(math141, .midterm, weight: 60, entries: [
            gradeEntry(score: 78, daysAgo: 607),
            gradeEntry(score: 75, daysAgo: 584),
            gradeEntry(score: 80, daysAgo: 561),
            gradeEntry(score: 77, daysAgo: 542)
        ])
        addElement(math141, .final, weight: 40, entries: [
            gradeEntry(score: 76, daysAgo: 530)
        ])
    }

    // MARK: - Semester 2  (Spring 2024/25 — fully graded)
    // Courses: PHYS122 (BA), CENG112 (BB), ENG102 (AA),
    //          MATH142 (AA), MATH144 (BB), ECON106 (AA), GCC101 (AA)

    private static func buildSemester2(context: ModelContext) {
        let s = Semester(name: "Spring 2024/25", order: 2)
        context.insert(s)

        // PHYS122 — General Physics II  → BA (3.5)
        // Instructor: Evren Ataman  |  4 credits
        // Elements: Homework×2, Midterm×2, Final×1, Lab×8, Lab Final×1
        let phys122 = course("PHYS122", "General Physics II",
                             credit: 4, instructor: "Evren Ataman",
                             grade: .ba, context: context, semester: s)
        addElement(phys122, .homework, weight: 10, entries: [
            gradeEntry(score: 90, daysAgo: 450),
            gradeEntry(score: 89, daysAgo: 410)
        ])
        addElement(phys122, .midterm, weight: 25, entries: [
            gradeEntry(score: 85, daysAgo: 445),
            gradeEntry(score: 86, daysAgo: 415)
        ])
        addElement(phys122, .final, weight: 35, entries: [
            gradeEntry(score: 87, daysAgo: 370)
        ])
        addElement(phys122, .lab, weight: 30, entries: [
            gradeEntry(score: 88, daysAgo: 460),
            gradeEntry(score: 90, daysAgo: 448),
            gradeEntry(score: 87, daysAgo: 436),
            gradeEntry(score: 89, daysAgo: 424),
            gradeEntry(score: 91, daysAgo: 412),
            gradeEntry(score: 88, daysAgo: 400),
            gradeEntry(score: 90, daysAgo: 388),
            gradeEntry(score: 87, daysAgo: 376),
            gradeEntry(score: 91, daysAgo: 370)   // Lab Final
        ])

        // CENG112 — Programming Fundamentals  → BB (3.0)
        // Instructor: Emrah İnan  |  3 credits
        // Elements: Homework×5, GitHub HW×5, Quiz×11, Midterm×7, Final×2
        let ceng112 = course("CENG112", "Programming Fundamentals",
                             credit: 3, instructor: "Emrah İnan",
                             grade: .bb, context: context, semester: s)
        addElement(ceng112, .homework, weight: 15, entries: [
            gradeEntry(score: 82, daysAgo: 465),
            gradeEntry(score: 85, daysAgo: 450),
            gradeEntry(score: 88, daysAgo: 435),
            gradeEntry(score: 79, daysAgo: 420),
            gradeEntry(score: 84, daysAgo: 405),
            // GitHub Homeworks (5)
            gradeEntry(score: 90, daysAgo: 395),
            gradeEntry(score: 88, daysAgo: 380),
            gradeEntry(score: 92, daysAgo: 365),
            gradeEntry(score: 86, daysAgo: 390),
            gradeEntry(score: 85, daysAgo: 410)
        ])
        addElement(ceng112, .midterm, weight: 30, entries: [
            gradeEntry(score: 72, daysAgo: 460),
            gradeEntry(score: 78, daysAgo: 447),
            gradeEntry(score: 75, daysAgo: 434),
            gradeEntry(score: 80, daysAgo: 421),
            gradeEntry(score: 76, daysAgo: 408),
            gradeEntry(score: 79, daysAgo: 395),
            gradeEntry(score: 74, daysAgo: 382)
        ])
        addElement(ceng112, .quiz, weight: 20, entries: [
            gradeEntry(score: 80, daysAgo: 458),
            gradeEntry(score: 77, daysAgo: 450),
            gradeEntry(score: 83, daysAgo: 442),
            gradeEntry(score: 75, daysAgo: 434),
            gradeEntry(score: 82, daysAgo: 426),
            gradeEntry(score: 79, daysAgo: 418),
            gradeEntry(score: 84, daysAgo: 410),
            gradeEntry(score: 78, daysAgo: 402),
            gradeEntry(score: 81, daysAgo: 394),
            gradeEntry(score: 76, daysAgo: 386),
            gradeEntry(score: 80, daysAgo: 378)
        ])
        addElement(ceng112, .final, weight: 35, entries: [
            gradeEntry(score: 79, daysAgo: 372),
            gradeEntry(score: 77, daysAgo: 370)
        ])

        // ENG102 — Academic English II  → AA (4.0)
        // Instructor: Seda Altıner  |  3 credits
        // Elements: Homework×1, Midterm×4, Final×2
        let eng102 = course("ENG102", "Academic English II",
                            credit: 3, instructor: "Seda Altıner",
                            grade: .aa, context: context, semester: s)
        addElement(eng102, .homework, weight: 20, entries: [
            gradeEntry(score: 96, daysAgo: 455)
        ])
        addElement(eng102, .midterm, weight: 40, entries: [
            gradeEntry(score: 92, daysAgo: 448),
            gradeEntry(score: 94, daysAgo: 420),
            gradeEntry(score: 91, daysAgo: 400),
            gradeEntry(score: 93, daysAgo: 385)
        ])
        addElement(eng102, .final, weight: 40, entries: [
            gradeEntry(score: 95, daysAgo: 372),
            gradeEntry(score: 93, daysAgo: 370)
        ])

        // MATH142 — Calculus II  → AA (4.0)
        // Instructor: Orhun Kara  |  4 credits
        // Elements: Midterm×7, Final×2
        let math142 = course("MATH142", "Calculus II",
                             credit: 4, instructor: "Orhun Kara",
                             grade: .aa, context: context, semester: s)
        addElement(math142, .midterm, weight: 55, entries: [
            gradeEntry(score: 92, daysAgo: 462),
            gradeEntry(score: 90, daysAgo: 448),
            gradeEntry(score: 94, daysAgo: 434),
            gradeEntry(score: 91, daysAgo: 420),
            gradeEntry(score: 93, daysAgo: 406),
            gradeEntry(score: 89, daysAgo: 392),
            gradeEntry(score: 95, daysAgo: 382)
        ])
        addElement(math142, .final, weight: 45, entries: [
            gradeEntry(score: 93, daysAgo: 372),
            gradeEntry(score: 91, daysAgo: 370)
        ])

        // MATH144 — Linear Algebra  → BB (3.0)
        // Instructor: Ahmet Batal  |  3 credits
        // Elements: Homework×3, Midterm×2, Final×2
        let math144 = course("MATH144", "Linear Algebra",
                             credit: 3, instructor: "Ahmet Batal",
                             grade: .bb, context: context, semester: s)
        addElement(math144, .homework, weight: 10, entries: [
            gradeEntry(score: 80, daysAgo: 458),
            gradeEntry(score: 78, daysAgo: 432),
            gradeEntry(score: 82, daysAgo: 406)
        ])
        addElement(math144, .midterm, weight: 50, entries: [
            gradeEntry(score: 76, daysAgo: 445),
            gradeEntry(score: 78, daysAgo: 415)
        ])
        addElement(math144, .final, weight: 40, entries: [
            gradeEntry(score: 77, daysAgo: 372),
            gradeEntry(score: 75, daysAgo: 370)
        ])

        // ECON106 — Introduction to Economics  → AA (4.0)
        // Instructor: Burak Dindaroğlu  |  3 credits
        // Elements: Homework×1, Midterm×1, Final×1
        let econ106 = course("ECON106", "Introduction to Economics",
                             credit: 3, instructor: "Burak Dindaroğlu",
                             grade: .aa, context: context, semester: s)
        addElement(econ106, .homework, weight: 20, entries: [
            gradeEntry(score: 97, daysAgo: 450)
        ])
        addElement(econ106, .midterm, weight: 30, entries: [
            gradeEntry(score: 93, daysAgo: 435)
        ])
        addElement(econ106, .final, weight: 50, entries: [
            gradeEntry(score: 95, daysAgo: 370)
        ])

        // GCC101 — General Culture and Civilization I  → AA (4.0)
        // Instructor: Ebru Aslan Çallıoğlu  |  0 credits (non-credit elective)
        // Elements: Homework×2, Quiz×5, Midterm×5, Final×2
        let gcc101 = course("GCC101", "General Culture and Civilization I",
                            credit: 0, instructor: "Ebru Aslan Çallıoğlu",
                            grade: .aa, context: context, semester: s)
        addElement(gcc101, .homework, weight: 10, entries: [
            gradeEntry(score: 95, daysAgo: 458),
            gradeEntry(score: 97, daysAgo: 420)
        ])
        addElement(gcc101, .quiz, weight: 20, entries: [
            gradeEntry(score: 92, daysAgo: 455),
            gradeEntry(score: 94, daysAgo: 440),
            gradeEntry(score: 91, daysAgo: 425),
            gradeEntry(score: 95, daysAgo: 410),
            gradeEntry(score: 93, daysAgo: 395)
        ])
        addElement(gcc101, .midterm, weight: 30, entries: [
            gradeEntry(score: 90, daysAgo: 450),
            gradeEntry(score: 93, daysAgo: 430),
            gradeEntry(score: 91, daysAgo: 410),
            gradeEntry(score: 94, daysAgo: 393),
            gradeEntry(score: 92, daysAgo: 380)
        ])
        addElement(gcc101, .final, weight: 40, entries: [
            gradeEntry(score: 94, daysAgo: 372),
            gradeEntry(score: 92, daysAgo: 370)
        ])
    }

    // MARK: - Semester 3  (Fall 2025/26 — fully graded)
    // Courses: CENG211 (BA), CENG213 (BA), CENG215 (BA),
    //          ART210 (AA), HIST201 (S/pass), MATH255 (BA), TURK201 (S/pass)

    private static func buildSemester3(context: ModelContext) {
        let s = Semester(name: "Fall 2025/26", order: 3)
        context.insert(s)

        // CENG211 — Object-Oriented Programming  → BA (3.5)
        // Instructor: Tuğkan Tuğlular  |  3 credits
        // Elements: Homework×4, Quiz×4+SuperQuiz×2, Midterm×1, Final×1
        let ceng211 = course("CENG211", "Object-Oriented Programming",
                             credit: 3, instructor: "Tuğkan Tuğlular",
                             grade: .ba, context: context, semester: s)
        addElement(ceng211, .homework, weight: 15, entries: [
            gradeEntry(score: 88, daysAgo: 248),
            gradeEntry(score: 90, daysAgo: 220),
            gradeEntry(score: 85, daysAgo: 192),
            gradeEntry(score: 91, daysAgo: 170)
        ])
        addElement(ceng211, .midterm, weight: 30, entries: [
            gradeEntry(score: 86, daysAgo: 210)
        ])
        addElement(ceng211, .quiz, weight: 15, entries: [
            gradeEntry(score: 82, daysAgo: 240),
            gradeEntry(score: 85, daysAgo: 225),
            gradeEntry(score: 88, daysAgo: 205),
            gradeEntry(score: 84, daysAgo: 190),
            gradeEntry(score: 90, daysAgo: 180),   // Super Quiz 1
            gradeEntry(score: 87, daysAgo: 168)    // Super Quiz 2
        ])
        addElement(ceng211, .final, weight: 40, entries: [
            gradeEntry(score: 87, daysAgo: 165)
        ])

        // CENG213 — Database Systems  → BA (3.5)
        // Instructor: Selma Tekir  |  3 credits
        // Elements: Homework×2, Midterm×1, Final×1
        let ceng213 = course("CENG213", "Database Systems",
                             credit: 3, instructor: "Selma Tekir",
                             grade: .ba, context: context, semester: s)
        addElement(ceng213, .homework, weight: 20, entries: [
            gradeEntry(score: 90, daysAgo: 240),
            gradeEntry(score: 88, daysAgo: 200)
        ])
        addElement(ceng213, .midterm, weight: 30, entries: [
            gradeEntry(score: 85, daysAgo: 210)
        ])
        addElement(ceng213, .final, weight: 50, entries: [
            gradeEntry(score: 86, daysAgo: 165)
        ])

        // CENG215 — System Programming  → BA (3.5)
        // Instructor: Tolga Ayav  |  4 credits
        // Elements: Lab×2, Midterm×1, Final×1
        let ceng215 = course("CENG215", "System Programming",
                             credit: 4, instructor: "Tolga Ayav",
                             grade: .ba, context: context, semester: s)
        addElement(ceng215, .lab, weight: 20, entries: [
            gradeEntry(score: 88, daysAgo: 230),
            gradeEntry(score: 86, daysAgo: 195)
        ])
        addElement(ceng215, .midterm, weight: 30, entries: [
            gradeEntry(score: 84, daysAgo: 210)
        ])
        addElement(ceng215, .final, weight: 50, entries: [
            gradeEntry(score: 85, daysAgo: 165)
        ])

        // ART210 — Fine Arts Elective  → AA (4.0)
        // Instructor: Mahmut Sözer  |  3 credits
        // Elements: Midterm×1, Final×1
        let art210 = course("ART210", "Fine Arts Elective",
                            credit: 3, instructor: "Mahmut Sözer",
                            grade: .aa, context: context, semester: s)
        addElement(art210, .midterm, weight: 40, entries: [
            gradeEntry(score: 94, daysAgo: 210)
        ])
        addElement(art210, .final, weight: 60, entries: [
            gradeEntry(score: 96, daysAgo: 165)
        ])

        // HIST201 — Principles of Ataturk Revolution I  → S (pass/fail, 0 credits)
        // Instructor: Mustafa İlter  |  0 credits
        // Elements: Final×1
        let hist201 = course("HIST201", "Principles of Ataturk Revolution I",
                             credit: 0, instructor: "Mustafa İlter",
                             grade: nil, context: context, semester: s)
        addElement(hist201, .final, weight: 100, entries: [
            gradeEntry(score: 80, daysAgo: 165)
        ])

        // MATH255 — Probability and Statistics  → BA (3.5)
        // Instructor: Gökhan Şahan  |  4 credits
        // Elements: Midterm×3, Final×1
        let math255 = course("MATH255", "Probability and Statistics",
                             credit: 4, instructor: "Gökhan Şahan",
                             grade: .ba, context: context, semester: s)
        addElement(math255, .midterm, weight: 50, entries: [
            gradeEntry(score: 86, daysAgo: 238),
            gradeEntry(score: 83, daysAgo: 210),
            gradeEntry(score: 85, daysAgo: 182)
        ])
        addElement(math255, .final, weight: 50, entries: [
            gradeEntry(score: 85, daysAgo: 165)
        ])

        // TURK201 — Turkish Language I  → S (pass/fail, 0 credits)
        // Instructor: Doğan Evecen  |  0 credits
        // Elements: Final×1
        let turk201 = course("TURK201", "Turkish Language I",
                             credit: 0, instructor: "Doğan Evecen",
                             grade: nil, context: context, semester: s)
        addElement(turk201, .final, weight: 100, entries: [
            gradeEntry(score: 78, daysAgo: 165)
        ])
    }

    // MARK: - Semester 4  (Spring 2025/26 — active, finals week)
    // Courses: CENG212, CENG214, CENG216, CENG218, CENG222, HIST202, TURK202
    // No letter grades — finals just completed or imminent.

    private static func buildSemester4(context: ModelContext) {
        let s = Semester(name: "Spring 2025/26", order: 4)
        context.insert(s)

        // CENG212 — Concepts of Programming Languages
        // Instructor: Samet Tenekeci  |  3 credits
        // Elements: Homework×2, Midterm×1, Final×1
        let ceng212 = course("CENG212", "Concepts of Programming Languages",
                             credit: 3, instructor: "Samet Tenekeci",
                             grade: nil, context: context, semester: s)
        addElement(ceng212, .homework, weight: 20, entries: [
            gradeEntry(score: 88, daysAgo: 115),
            gradeEntry(score: 82, daysAgo: 85)
        ])
        addElement(ceng212, .midterm, weight: 30, entries: [
            gradeEntry(score: 79, daysAgo: 72)
        ])
        addElement(ceng212, .final, weight: 50, entries: [
            gradeEntry(score: nil, daysAgo: 3, status: .studying)
        ])

        // CENG214 — Logic Design
        // Instructor: Burak Galip Aslan  |  4 credits
        // Elements: Homework×1, Lab×10, Midterm×1, Final×1
        let ceng214 = course("CENG214", "Logic Design",
                             credit: 4, instructor: "Burak Galip Aslan",
                             grade: nil, context: context, semester: s)
        addElement(ceng214, .homework, weight: 10, entries: [
            gradeEntry(score: 91, daysAgo: 110)
        ])
        addElement(ceng214, .lab, weight: 30, entries: [
            gradeEntry(score: 88, daysAgo: 120),
            gradeEntry(score: 90, daysAgo: 110),
            gradeEntry(score: 87, daysAgo: 100),
            gradeEntry(score: 92, daysAgo: 90),
            gradeEntry(score: 89, daysAgo: 80),
            gradeEntry(score: 91, daysAgo: 70),
            gradeEntry(score: 93, daysAgo: 60),
            gradeEntry(score: 88, daysAgo: 50),
            gradeEntry(score: 90, daysAgo: 40),
            gradeEntry(score: 94, daysAgo: 30)
        ])
        addElement(ceng214, .midterm, weight: 25, entries: [
            gradeEntry(score: 86, daysAgo: 68)
        ])
        addElement(ceng214, .final, weight: 35, entries: [
            gradeEntry(score: nil, daysAgo: 1, status: .studying)
        ])

        // CENG216 — Numerical Computation
        // Instructor: Furkan Eren Uzyıldırım  |  3 credits
        // Elements: Homework×4, Midterm×2, Final×1
        let ceng216 = course("CENG216", "Numerical Computation",
                             credit: 3, instructor: "Furkan Eren Uzyıldırım",
                             grade: nil, context: context, semester: s)
        addElement(ceng216, .homework, weight: 20, entries: [
            gradeEntry(score: 84, daysAgo: 118),
            gradeEntry(score: 80, daysAgo: 96),
            gradeEntry(score: 88, daysAgo: 74),
            gradeEntry(score: 85, daysAgo: 52)
        ])
        addElement(ceng216, .midterm, weight: 40, entries: [
            gradeEntry(score: 77, daysAgo: 80),
            gradeEntry(score: 80, daysAgo: 48)
        ])
        addElement(ceng216, .final, weight: 40, entries: [
            gradeEntry(score: nil, daysAgo: 5, status: .notStarted)
        ])

        // CENG218 — Analysis and Design of Algorithms
        // Instructor: Altuğ Yiğit  |  3 credits
        // Elements: Homework×3, Quiz×5, Midterm×2, Final×1
        let ceng218 = course("CENG218", "Analysis and Design of Algorithms",
                             credit: 3, instructor: "Altuğ Yiğit",
                             grade: nil, context: context, semester: s)
        addElement(ceng218, .homework, weight: 15, entries: [
            gradeEntry(score: 82, daysAgo: 112),
            gradeEntry(score: 88, daysAgo: 78),
            gradeEntry(score: 85, daysAgo: 44)
        ])
        addElement(ceng218, .quiz, weight: 15, entries: [
            gradeEntry(score: 72, daysAgo: 105),
            gradeEntry(score: 78, daysAgo: 91),
            gradeEntry(score: 70, daysAgo: 77),
            gradeEntry(score: 82, daysAgo: 63),
            gradeEntry(score: 80, daysAgo: 35)
        ])
        addElement(ceng218, .midterm, weight: 30, entries: [
            gradeEntry(score: 78, daysAgo: 83),
            gradeEntry(score: 80, daysAgo: 53)
        ])
        addElement(ceng218, .final, weight: 40, entries: [
            gradeEntry(score: nil, daysAgo: 2, status: .studying)
        ])

        // CENG222 — Probability and Statistics
        // Instructor: Burak Galip Arslan  |  3 credits
        // Elements: Lab×2, Midterm×1, Final×1
        let ceng222 = course("CENG222", "Probability and Statistics",
                             credit: 3, instructor: "Burak Galip Arslan",
                             grade: nil, context: context, semester: s)
        addElement(ceng222, .lab, weight: 20, entries: [
            gradeEntry(score: 90, daysAgo: 98),
            gradeEntry(score: 92, daysAgo: 56)
        ])
        addElement(ceng222, .midterm, weight: 35, entries: [
            gradeEntry(score: 87, daysAgo: 76)
        ])
        addElement(ceng222, .final, weight: 45, entries: [
            gradeEntry(score: nil, daysAgo: 4, status: .notStarted)
        ])

        // HIST202 — Principles of Ataturk Revolution II  (pass/fail, 0 credits)
        // Elements: Final×1
        let hist202 = course("HIST202", "Principles of Ataturk Revolution II",
                             credit: 0, instructor: "",
                             grade: nil, context: context, semester: s)
        addElement(hist202, .final, weight: 100, entries: [
            gradeEntry(score: nil, daysAgo: 6, status: .notStarted)
        ])

        // TURK202 — Turkish Language II  (pass/fail, 0 credits)
        // Elements: Final×1
        let turk202 = course("TURK202", "Turkish Language II",
                             credit: 0, instructor: "",
                             grade: nil, context: context, semester: s)
        addElement(turk202, .final, weight: 100, entries: [
            gradeEntry(score: nil, daysAgo: 7, status: .notStarted)
        ])
    }

    // MARK: - Helpers

    @discardableResult
    private static func course(_ code: String, _ name: String,
                                credit: Double,
                                instructor: String,
                                grade: LetterGrade?,
                                context: ModelContext,
                                semester: Semester) -> Course {
        let c = Course(code: code, name: name, credit: credit,
                       instructor: instructor, letterGradeRaw: grade?.rawValue)
        c.semester = semester
        context.insert(c)
        return c
    }

    private static func addElement(_ course: Course,
                                   _ category: GradeCategory,
                                   weight: Double,
                                   entries: [GradeEntry]) {
        let el = GradeElement(category: category, weight: weight)
        el.course = course
        for (i, entry) in entries.enumerated() {
            entry.order = i
            entry.element = el
            el.entries.append(entry)
        }
        course.elements.append(el)
    }

    private static func gradeEntry(score: Double?,
                                   daysAgo: Int = 0,
                                   daysFromNow: Int = 0,
                                   status: StudyStatus = .done) -> GradeEntry {
        let calendar = Calendar.current
        let date: Date
        if daysAgo > 0 {
            date = calendar.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
        } else if daysFromNow > 0 {
            date = calendar.date(byAdding: .day, value: daysFromNow, to: .now) ?? .now
        } else {
            date = .now
        }
        return GradeEntry(order: 0, dueDate: date, score: score, status: status)
    }
}
