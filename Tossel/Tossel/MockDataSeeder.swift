//
//  MockDataSeeder.swift
//  Tossel
//
//  Seeds the database with fictional sample data ("Sample data" in onboarding,
//  "Load sample data" in Settings, and the debug demo store).
//
//  Courses, instructors and marks are made up and span several subjects, so
//  nothing points at a particular school, department or person.
//
//  Hierarchy seeded:
//    Semester 1 — Fall 2024/25   (fully graded)
//    Semester 2 — Spring 2024/25 (fully graded)
//    Semester 3 — Fall 2025/26   (fully graded)
//    Semester 4 — Spring 2025/26 (fully graded, with exact assessment dates)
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
    // Courses: CS101 (BB), PHYS101 (CC), ENG101 (AA),
    //          CS110 (BA), BIO101 (BB), MATH101 (BB)

    private static func buildSemester1(context: ModelContext) {
        let s = Semester(name: "Fall 2024/25", order: 1)
        context.insert(s)

        // CS101 — Introduction to Computing  → BB (3.0)
        // Instructor: Dr. Morgan  |  3 credits
        // Elements: Homework×3, Midterm×1, Final×1
        let cs101 = course("CS101", "Introduction to Computing",
                             credit: 3, instructor: "Dr. Morgan",
                             grade: .bb, context: context, semester: s)
        addElement(cs101, .homework, weight: 30, entries: [
            gradeEntry(score: 85, daysAgo: 620),
            gradeEntry(score: 88, daysAgo: 590),
            gradeEntry(score: 82, daysAgo: 560)
        ])
        addElement(cs101, .midterm, weight: 30, entries: [
            gradeEntry(score: 77, daysAgo: 575)
        ])
        addElement(cs101, .final, weight: 40, entries: [
            gradeEntry(score: 79, daysAgo: 530)
        ])

        // PHYS101 — General Physics I  → CC (2.0)
        // Instructor: Dr. Patel  |  4 credits
        // Elements: Homework×2, Midterm×1, Final×1, Lab×8
        let phys101 = course("PHYS101", "General Physics I",
                             credit: 4, instructor: "Dr. Patel",
                             grade: .cc, context: context, semester: s)
        addElement(phys101, .homework, weight: 15, entries: [
            gradeEntry(score: 72, daysAgo: 615),
            gradeEntry(score: 75, daysAgo: 570)
        ])
        addElement(phys101, .midterm, weight: 25, entries: [
            gradeEntry(score: 62, daysAgo: 575)
        ])
        addElement(phys101, .final, weight: 35, entries: [
            gradeEntry(score: 58, daysAgo: 530)
        ])
        addElement(phys101, .lab, weight: 25, entries: [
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
        // Instructor: Ms. Rivera  |  3 credits
        // Elements: Homework×1, Midterm×3, Final×1
        let eng101 = course("ENG101", "Academic English I",
                            credit: 3, instructor: "Ms. Rivera",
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

        // CS110 — Programming I  → BA (3.5)
        // Instructor: Dr. Chen  |  4 credits
        // Elements: Homework×3, Quiz×9, Midterm×6, Final×1
        let cs110 = course("CS110", "Programming I",
                             credit: 4, instructor: "Dr. Chen",
                             grade: .ba, context: context, semester: s)
        addElement(cs110, .homework, weight: 15, entries: [
            gradeEntry(score: 88, daysAgo: 618),
            gradeEntry(score: 85, daysAgo: 590),
            gradeEntry(score: 90, daysAgo: 562)
        ])
        addElement(cs110, .quiz, weight: 20, entries: [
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
        addElement(cs110, .midterm, weight: 25, entries: [
            gradeEntry(score: 82, daysAgo: 608),
            gradeEntry(score: 78, daysAgo: 592),
            gradeEntry(score: 85, daysAgo: 576),
            gradeEntry(score: 80, daysAgo: 560),
            gradeEntry(score: 83, daysAgo: 548),
            gradeEntry(score: 86, daysAgo: 538)
        ])
        addElement(cs110, .final, weight: 40, entries: [
            gradeEntry(score: 84, daysAgo: 530)
        ])

        // BIO101 — Introduction to Biology  → BB (3.0)
        // Instructor: Dr. Okafor  |  3 credits
        // Elements: Homework×2, Quiz×5, Midterm×5, Final×1
        let bio101 = course("BIO101", "Introduction to Biology",
                             credit: 3, instructor: "Dr. Okafor",
                             grade: .bb, context: context, semester: s)
        addElement(bio101, .homework, weight: 10, entries: [
            gradeEntry(score: 82, daysAgo: 614),
            gradeEntry(score: 78, daysAgo: 572)
        ])
        addElement(bio101, .quiz, weight: 20, entries: [
            gradeEntry(score: 75, daysAgo: 610),
            gradeEntry(score: 72, daysAgo: 595),
            gradeEntry(score: 78, daysAgo: 579),
            gradeEntry(score: 74, daysAgo: 563),
            gradeEntry(score: 76, daysAgo: 547)
        ])
        addElement(bio101, .midterm, weight: 30, entries: [
            gradeEntry(score: 79, daysAgo: 602),
            gradeEntry(score: 76, daysAgo: 585),
            gradeEntry(score: 80, daysAgo: 568),
            gradeEntry(score: 74, daysAgo: 551),
            gradeEntry(score: 77, daysAgo: 539)
        ])
        addElement(bio101, .final, weight: 40, entries: [
            gradeEntry(score: 76, daysAgo: 530)
        ])

        // MATH101 — Calculus I  → BB (3.0)
        // Instructor: Dr. Novak  |  4 credits
        // Elements: Midterm×4, Final×1
        let math101 = course("MATH101", "Calculus I",
                             credit: 4, instructor: "Dr. Novak",
                             grade: .bb, context: context, semester: s)
        addElement(math101, .midterm, weight: 60, entries: [
            gradeEntry(score: 78, daysAgo: 607),
            gradeEntry(score: 75, daysAgo: 584),
            gradeEntry(score: 80, daysAgo: 561),
            gradeEntry(score: 77, daysAgo: 542)
        ])
        addElement(math101, .final, weight: 40, entries: [
            gradeEntry(score: 76, daysAgo: 530)
        ])
    }

    // MARK: - Semester 2  (Spring 2024/25 — fully graded)
    // Courses: PHYS102 (BA), CS120 (BB), ENG102 (AA),
    //          MATH102 (AA), MATH120 (BB), ECON101 (AA), HUM101 (AA)

    private static func buildSemester2(context: ModelContext) {
        let s = Semester(name: "Spring 2024/25", order: 2)
        context.insert(s)

        // PHYS102 — General Physics II  → BA (3.5)
        // Instructor: Dr. Patel  |  4 credits
        // Elements: Homework×2, Midterm×2, Final×1, Lab×8, Lab Final×1
        let phys102 = course("PHYS102", "General Physics II",
                             credit: 4, instructor: "Dr. Patel",
                             grade: .ba, context: context, semester: s)
        addElement(phys102, .homework, weight: 10, entries: [
            gradeEntry(score: 90, daysAgo: 450),
            gradeEntry(score: 89, daysAgo: 410)
        ])
        addElement(phys102, .midterm, weight: 25, entries: [
            gradeEntry(score: 85, daysAgo: 445),
            gradeEntry(score: 86, daysAgo: 415)
        ])
        addElement(phys102, .final, weight: 35, entries: [
            gradeEntry(score: 87, daysAgo: 370)
        ])
        addElement(phys102, .lab, weight: 30, entries: [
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

        // CS120 — Programming II  → BB (3.0)
        // Instructor: Dr. Silva  |  3 credits
        // Elements: Homework×5, GitHub HW×5, Quiz×11, Midterm×7, Final×2
        let cs120 = course("CS120", "Programming II",
                             credit: 3, instructor: "Dr. Silva",
                             grade: .bb, context: context, semester: s)
        addElement(cs120, .homework, weight: 15, entries: [
            gradeEntry(score: 82, daysAgo: 465),
            gradeEntry(score: 85, daysAgo: 450),
            gradeEntry(score: 88, daysAgo: 435),
            gradeEntry(score: 79, daysAgo: 420),
            gradeEntry(score: 84, daysAgo: 405),
            // Project homeworks (5)
            gradeEntry(score: 90, daysAgo: 395),
            gradeEntry(score: 88, daysAgo: 380),
            gradeEntry(score: 92, daysAgo: 365),
            gradeEntry(score: 86, daysAgo: 390),
            gradeEntry(score: 85, daysAgo: 410)
        ])
        addElement(cs120, .midterm, weight: 30, entries: [
            gradeEntry(score: 72, daysAgo: 460),
            gradeEntry(score: 78, daysAgo: 447),
            gradeEntry(score: 75, daysAgo: 434),
            gradeEntry(score: 80, daysAgo: 421),
            gradeEntry(score: 76, daysAgo: 408),
            gradeEntry(score: 79, daysAgo: 395),
            gradeEntry(score: 74, daysAgo: 382)
        ])
        addElement(cs120, .quiz, weight: 20, entries: [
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
        addElement(cs120, .final, weight: 35, entries: [
            gradeEntry(score: 79, daysAgo: 372),
            gradeEntry(score: 77, daysAgo: 370)
        ])

        // ENG102 — Academic English II  → AA (4.0)
        // Instructor: Ms. Larsen  |  3 credits
        // Elements: Homework×1, Midterm×4, Final×2
        let eng102 = course("ENG102", "Academic English II",
                            credit: 3, instructor: "Ms. Larsen",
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

        // MATH102 — Calculus II  → AA (4.0)
        // Instructor: Dr. Haddad  |  4 credits
        // Elements: Midterm×7, Final×2
        let math102 = course("MATH102", "Calculus II",
                             credit: 4, instructor: "Dr. Haddad",
                             grade: .aa, context: context, semester: s)
        addElement(math102, .midterm, weight: 55, entries: [
            gradeEntry(score: 92, daysAgo: 462),
            gradeEntry(score: 90, daysAgo: 448),
            gradeEntry(score: 94, daysAgo: 434),
            gradeEntry(score: 91, daysAgo: 420),
            gradeEntry(score: 93, daysAgo: 406),
            gradeEntry(score: 89, daysAgo: 392),
            gradeEntry(score: 95, daysAgo: 382)
        ])
        addElement(math102, .final, weight: 45, entries: [
            gradeEntry(score: 93, daysAgo: 372),
            gradeEntry(score: 91, daysAgo: 370)
        ])

        // MATH120 — Linear Algebra  → BB (3.0)
        // Instructor: Dr. Kim  |  3 credits
        // Elements: Homework×3, Midterm×2, Final×2
        let math120 = course("MATH120", "Linear Algebra",
                             credit: 3, instructor: "Dr. Kim",
                             grade: .bb, context: context, semester: s)
        addElement(math120, .homework, weight: 10, entries: [
            gradeEntry(score: 80, daysAgo: 458),
            gradeEntry(score: 78, daysAgo: 432),
            gradeEntry(score: 82, daysAgo: 406)
        ])
        addElement(math120, .midterm, weight: 50, entries: [
            gradeEntry(score: 76, daysAgo: 445),
            gradeEntry(score: 78, daysAgo: 415)
        ])
        addElement(math120, .final, weight: 40, entries: [
            gradeEntry(score: 77, daysAgo: 372),
            gradeEntry(score: 75, daysAgo: 370)
        ])

        // ECON101 — Introduction to Economics  → AA (4.0)
        // Instructor: Dr. Moreau  |  3 credits
        // Elements: Homework×1, Midterm×1, Final×1
        let econ101 = course("ECON101", "Introduction to Economics",
                             credit: 3, instructor: "Dr. Moreau",
                             grade: .aa, context: context, semester: s)
        addElement(econ101, .homework, weight: 20, entries: [
            gradeEntry(score: 97, daysAgo: 450)
        ])
        addElement(econ101, .midterm, weight: 30, entries: [
            gradeEntry(score: 93, daysAgo: 435)
        ])
        addElement(econ101, .final, weight: 50, entries: [
            gradeEntry(score: 95, daysAgo: 370)
        ])

        // HUM101 — Culture and Civilization  → AA (4.0)
        // Instructor: Dr. Rossi  |  0 credits (non-credit elective)
        // Elements: Homework×2, Quiz×5, Midterm×5, Final×2
        let hum101 = course("HUM101", "Culture and Civilization",
                            credit: 0, instructor: "Dr. Rossi",
                            grade: .aa, context: context, semester: s)
        addElement(hum101, .homework, weight: 10, entries: [
            gradeEntry(score: 95, daysAgo: 458),
            gradeEntry(score: 97, daysAgo: 420)
        ])
        addElement(hum101, .quiz, weight: 20, entries: [
            gradeEntry(score: 92, daysAgo: 455),
            gradeEntry(score: 94, daysAgo: 440),
            gradeEntry(score: 91, daysAgo: 425),
            gradeEntry(score: 95, daysAgo: 410),
            gradeEntry(score: 93, daysAgo: 395)
        ])
        addElement(hum101, .midterm, weight: 30, entries: [
            gradeEntry(score: 90, daysAgo: 450),
            gradeEntry(score: 93, daysAgo: 430),
            gradeEntry(score: 91, daysAgo: 410),
            gradeEntry(score: 94, daysAgo: 393),
            gradeEntry(score: 92, daysAgo: 380)
        ])
        addElement(hum101, .final, weight: 40, entries: [
            gradeEntry(score: 94, daysAgo: 372),
            gradeEntry(score: 92, daysAgo: 370)
        ])
    }

    // MARK: - Semester 3  (Fall 2025/26 — fully graded)
    // Courses: CS201 (BA), CS210 (BA), CHEM101 (BA),
    //          ART210 (AA), HIST101 (S/pass), STAT201 (BA), WRIT101 (S/pass)

    private static func buildSemester3(context: ModelContext) {
        let s = Semester(name: "Fall 2025/26", order: 3)
        context.insert(s)

        // CS201 — Object-Oriented Programming  → BA (3.5)
        // Instructor: Dr. Andersen  |  3 credits
        // Elements: Homework×4, Quiz×4+SuperQuiz×2, Midterm×1, Final×1
        let cs201 = course("CS201", "Object-Oriented Programming",
                             credit: 3, instructor: "Dr. Andersen",
                             grade: .ba, context: context, semester: s)
        addElement(cs201, .homework, weight: 15, entries: [
            gradeEntry(score: 88, daysAgo: 248),
            gradeEntry(score: 90, daysAgo: 220),
            gradeEntry(score: 85, daysAgo: 192),
            gradeEntry(score: 91, daysAgo: 170)
        ])
        addElement(cs201, .midterm, weight: 30, entries: [
            gradeEntry(score: 86, daysAgo: 210)
        ])
        addElement(cs201, .quiz, weight: 15, entries: [
            gradeEntry(score: 82, daysAgo: 240),
            gradeEntry(score: 85, daysAgo: 225),
            gradeEntry(score: 88, daysAgo: 205),
            gradeEntry(score: 84, daysAgo: 190),
            gradeEntry(score: 90, daysAgo: 180),   // Super Quiz 1
            gradeEntry(score: 87, daysAgo: 168)    // Super Quiz 2
        ])
        addElement(cs201, .final, weight: 40, entries: [
            gradeEntry(score: 87, daysAgo: 165)
        ])

        // CS210 — Database Systems  → BA (3.5)
        // Instructor: Dr. Nakamura  |  3 credits
        // Elements: Homework×2, Midterm×1, Final×1
        let cs210 = course("CS210", "Database Systems",
                             credit: 3, instructor: "Dr. Nakamura",
                             grade: .ba, context: context, semester: s)
        addElement(cs210, .homework, weight: 20, entries: [
            gradeEntry(score: 90, daysAgo: 240),
            gradeEntry(score: 88, daysAgo: 200)
        ])
        addElement(cs210, .midterm, weight: 30, entries: [
            gradeEntry(score: 85, daysAgo: 210)
        ])
        addElement(cs210, .final, weight: 50, entries: [
            gradeEntry(score: 86, daysAgo: 165)
        ])

        // CHEM101 — General Chemistry  → BA (3.5)
        // Instructor: Dr. Weber  |  4 credits
        // Elements: Lab×2, Midterm×1, Final×1
        let chem101 = course("CHEM101", "General Chemistry",
                             credit: 4, instructor: "Dr. Weber",
                             grade: .ba, context: context, semester: s)
        addElement(chem101, .lab, weight: 20, entries: [
            gradeEntry(score: 88, daysAgo: 230),
            gradeEntry(score: 86, daysAgo: 195)
        ])
        addElement(chem101, .midterm, weight: 30, entries: [
            gradeEntry(score: 84, daysAgo: 210)
        ])
        addElement(chem101, .final, weight: 50, entries: [
            gradeEntry(score: 85, daysAgo: 165)
        ])

        // ART210 — Art History  → AA (4.0)
        // Instructor: Mr. Dubois  |  3 credits
        // Elements: Midterm×1, Final×1
        let art210 = course("ART210", "Art History",
                            credit: 3, instructor: "Mr. Dubois",
                            grade: .aa, context: context, semester: s)
        addElement(art210, .midterm, weight: 40, entries: [
            gradeEntry(score: 94, daysAgo: 210)
        ])
        addElement(art210, .final, weight: 60, entries: [
            gradeEntry(score: 96, daysAgo: 165)
        ])

        // HIST101 — World History I  → S (pass/fail, 0 credits)
        // Instructor: Dr. Byrne  |  0 credits
        // Elements: Final×1
        let hist101 = course("HIST101", "World History I",
                             credit: 0, instructor: "Dr. Byrne",
                             grade: nil, context: context, semester: s)
        addElement(hist101, .final, weight: 100, entries: [
            gradeEntry(score: 80, daysAgo: 165)
        ])

        // STAT201 — Probability and Statistics  → BA (3.5)
        // Instructor: Dr. Costa  |  4 credits
        // Elements: Midterm×3, Final×1
        let stat201 = course("STAT201", "Probability and Statistics",
                             credit: 4, instructor: "Dr. Costa",
                             grade: .ba, context: context, semester: s)
        addElement(stat201, .midterm, weight: 50, entries: [
            gradeEntry(score: 86, daysAgo: 238),
            gradeEntry(score: 83, daysAgo: 210),
            gradeEntry(score: 85, daysAgo: 182)
        ])
        addElement(stat201, .final, weight: 50, entries: [
            gradeEntry(score: 85, daysAgo: 165)
        ])

        // WRIT101 — Writing Seminar I  → S (pass/fail, 0 credits)
        // Instructor: Ms. Hughes  |  0 credits
        // Elements: Final×1
        let writ101 = course("WRIT101", "Writing Seminar I",
                             credit: 0, instructor: "Ms. Hughes",
                             grade: nil, context: context, semester: s)
        addElement(writ101, .final, weight: 100, entries: [
            gradeEntry(score: 78, daysAgo: 165)
        ])
    }

    // MARK: - Semester 4  (Spring 2025/26 — complete)
    //
    // Every assessment has an exact date and mark. Element weights:
    //
    //   PSYC101 → Final 45% + Midterm 35% + Homework 20%
    //   EE210 → Final + Midterm + Homework + Lab, summed directly
    //   MATH216 → Final 40% + Midterm 40% + Homework 20%
    //   CS218 → Final 35% + Midterm 45% + Homework 15% + Quiz 5%
    //   PHIL101 → Final + Midterm, summed directly
    //   HIST102 / WRIT102 → Final only (pass/fail, 0 credits)

    private static func buildSemester4(context: ModelContext) {
        let s = Semester(name: "Spring 2025/26", order: 4)
        context.insert(s)

        // PSYC101 — Introduction to Psychology  → CB (2.5)
        // Instructor: Dr. Ito  |  3 credits
        let psyc101 = course("PSYC101", "Introduction to Psychology",
                             credit: 3, instructor: "Dr. Ito",
                             grade: .cb, context: context, semester: s)
        addElement(psyc101, .homework, weight: 20, entries: [
            entry(score: 100, on: "2026-04-06"),
            entry(score: 92,  on: "2026-06-15")
        ])
        addElement(psyc101, .midterm, weight: 35, entries: [
            entry(score: 57, on: "2026-04-20")   // class avg 51.5
        ])
        addElement(psyc101, .final, weight: 45, entries: [
            entry(score: 73, on: "2026-06-22")
        ])

        // EE210 — Digital Logic  → AA (4.0)
        // Instructor: Dr. Ferreira  |  4 credits
        // Marks already carry their own weight, so they are summed directly:
        // 5 (hw) + 36 (labs) + 8 (midterm) + 35 (final) = 84.
        let ee210 = course("EE210", "Digital Logic",
                             credit: 4, instructor: "Dr. Ferreira",
                             grade: .aa, scoring: .directSum,
                             context: context, semester: s)
        addElement(ee210, .homework, weight: 0, entries: [
            entry(score: 5, on: "2026-03-17")
        ])
        addElement(ee210, .lab, weight: 0, entries: [
            entry(score: 4, on: "2026-03-10"),   // Lab 1
            entry(score: 4, on: "2026-03-24"),   // Lab 2
            entry(score: 0, on: "2026-03-31"),   // Lab 3
            entry(score: 4, on: "2026-04-07"),   // Lab 4
            entry(score: 4, on: "2026-04-21"),   // Lab 5
            entry(score: 4, on: "2026-04-28"),   // Lab 6
            entry(score: 4, on: "2026-05-05"),   // Lab 7
            entry(score: 4, on: "2026-05-12"),   // Lab 8
            entry(score: 4, on: "2026-06-04"),   // Lab 9
            entry(score: 4, on: "2026-06-11")    // Lab 10
        ])
        addElement(ee210, .midterm, weight: 0, entries: [
            entry(score: 8, on: "2026-04-16")    // class avg 6.4
        ])
        addElement(ee210, .final, weight: 0, entries: [
            entry(score: 35, on: "2026-06-18")
        ])

        // MATH216 — Numerical Methods  → BA (3.5)
        // Instructor: Dr. Chen  |  3 credits
        let math216 = course("MATH216", "Numerical Methods",
                             credit: 3, instructor: "Dr. Chen",
                             grade: .ba, context: context, semester: s)
        addElement(math216, .homework, weight: 20, entries: [
            entry(score: 95, on: "2026-03-27"),
            entry(score: 99, on: "2026-05-08"),
            entry(score: 97, on: "2026-06-15")
        ])
        addElement(math216, .midterm, weight: 40, entries: [
            entry(score: 60, on: "2026-04-10"),  // class avg 64.64
            entry(score: 74, on: "2026-05-22")   // class avg 61.76
        ])
        addElement(math216, .final, weight: 40, entries: [
            entry(score: 88, on: "2026-06-19")
        ])

        // CS218 — Algorithms  → BB (3.0)
        // Instructor: Dr. Reyes  |  3 credits
        let cs218 = course("CS218", "Algorithms",
                             credit: 3, instructor: "Dr. Reyes",
                             grade: .bb, context: context, semester: s)
        addElement(cs218, .homework, weight: 15, entries: [
            entry(score: 92, on: "2026-04-14"),
            entry(score: 95, on: "2026-05-24")
        ])
        addElement(cs218, .quiz, weight: 5, entries: [
            entry(score: 100, on: "2026-03-02"),  // Quiz 1
            entry(score: 100, on: "2026-03-09"),  // Quiz 2
            entry(score: 100, on: "2026-03-23"),  // Quiz 3
            entry(score: nil, on: "2026-04-20"),  // Quiz 4 — no mark recorded
            entry(score: 100, on: "2026-06-01")   // Quiz 5
        ])
        addElement(cs218, .midterm, weight: 45, entries: [
            entry(score: 78, on: "2026-04-13"),   // class avg 62.7
            entry(score: 81, on: "2026-05-11")    // class avg 67.94
        ])
        addElement(cs218, .final, weight: 35, entries: [
            entry(score: 70, on: "2026-06-22")
        ])

        // PHIL101 — Introduction to Philosophy  → BB (3.0)
        // Instructor: Dr. Grant  |  3 credits
        // Midterm and final points are summed directly: 21 + 39 = 60.
        // The two labs were completed but never marked, so they carry no weight.
        let phil101 = course("PHIL101", "Introduction to Philosophy",
                             credit: 3, instructor: "Dr. Grant",
                             grade: .bb, scoring: .directSum,
                             context: context, semester: s)
        addElement(phil101, .lab, weight: 0, entries: [
            entry(score: nil, on: "2026-03-12", status: .done),
            entry(score: nil, on: "2026-05-07", status: .done)
        ])
        addElement(phil101, .midterm, weight: 0, entries: [
            entry(score: 21, on: "2026-04-14")   // class avg 20.6
        ])
        addElement(phil101, .final, weight: 0, entries: [
            entry(score: 39, on: "2026-06-23")
        ])

        // HIST102 — World History II  → S (pass/fail, 0 credits)
        let hist102 = course("HIST102", "World History II",
                             credit: 0, instructor: "",
                             grade: .s, context: context, semester: s)
        addElement(hist102, .final, weight: 100, entries: [
            entry(score: 64, on: "2026-06-19")
        ])

        // WRIT102 — Writing Seminar II  → S (pass/fail, 0 credits)
        let writ102 = course("WRIT102", "Writing Seminar II",
                             credit: 0, instructor: "",
                             grade: .s, context: context, semester: s)
        addElement(writ102, .final, weight: 100, entries: [
            entry(score: nil, on: "2026-06-26", status: .done)  // no mark recorded
        ])
    }

    // MARK: - Helpers

    /// Sample grades on a 4.0 scale; stored as the nearest letter on the
    /// user's own scale (`.s` = its pass/fail letter, if it has one).
    enum SampleGrade {
        case aa, ba, bb, cb, cc, s
        var fourPoint: Double? {
            switch self {
            case .aa: return 4.0
            case .ba: return 3.5
            case .bb: return 3.0
            case .cb: return 2.5
            case .cc: return 2.0
            case .s:  return nil
            }
        }
    }

    @discardableResult
    private static func course(_ code: String, _ name: String,
                                credit: Double,
                                instructor: String,
                                grade: SampleGrade?,
                                scoring: ScoringMode = .weighted,
                                context: ModelContext,
                                semester: Semester) -> Course {
        let c = Course(code: code, name: name, credit: credit,
                       instructor: instructor, letterGradeRaw: grade.flatMap { LetterGrade.closest(toFourPoint: $0.fourPoint)?.rawValue },
                       scoringMode: scoring)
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

    /// Entry with an exact calendar date, e.g. `entry(score: 73, on: "2026-06-22")`.
    /// Used for Semester 4, whose assessments have exact dates.
    private static func entry(score: Double?,
                              on isoDate: String,
                              status: StudyStatus = .done) -> GradeEntry {
        GradeEntry(order: 0,
                   dueDate: isoFormatter.date(from: isoDate) ?? .now,
                   score: score,
                   status: status)
    }

    private static let isoFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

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
