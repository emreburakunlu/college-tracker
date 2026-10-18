//
//  AssistantAI.swift
//  Tossel
//
//  Turns a chat message into `AssistantCommand`s with Apple's on-device
//  model (iOS 26 + Apple Intelligence). Simple messages ("85 on midterm 2
//  of ceng213") are handled by `AssistantQuickReader` first — instantly and
//  on any iPhone; this is for everything else ("CENG463 counts the best 3
//  of 4 quizzes and the final needs at least 40").
//

import Foundation
import os
#if canImport(FoundationModels)
import FoundationModels
#endif

enum AssistantAI {

    private static let log = Logger(subsystem: "com.emre.CollegeTracker", category: "AssistantAI")

    struct Reply {
        var message: String
        var commands: [AssistantCommand]
    }

    static var isAvailable: Bool { SyllabusAI.availability == .available }

    static let helpText = "I can enter data for you — scores, letter grades, dates, new elements, weights and grading rules, or a new course. For example: “85 on midterm 2 of CENG213” or “CENG216 counts the best 3 of 4 quizzes”."


    /// What the model is told about the person's courses: every course in
    /// one line, plus the elements and entries of the ones the message
    /// mentions (or of the active semester).
    @MainActor
    static func context(for message: String, courses: [Course], active: Semester?) -> String {
        let mentioned = courses.filter { c in
            let code = SyllabusImport.normalizedCode(c.code)
            return !code.isEmpty && SyllabusImport.normalizedCode(message).contains(code)
        }
        let detailed = mentioned.isEmpty ? (active?.sortedCourses ?? []) : mentioned
        var lines = ["Today is \(Date.now.formatted(.dateTime.day().month(.wide).year())).",
                     "Courses (code – name – semester):"]
        for c in courses.prefix(60) {
            lines.append("- \(c.displayCode) – \(c.name) – \(c.semester?.name ?? "")\(c.semester?.isActive == true ? " (current)" : "")")
        }
        lines.append("Details:")
        for c in detailed.prefix(8) {
            let els = c.sortedElements.map { el in
                let entries = el.sortedEntries.map { e in
                    "\(el.label(for: e))\(e.score.map { " [\($0.trimmedString)]" } ?? "")"
                }.joined(separator: ", ")
                return "\(el.displayName) \(el.weight.trimmedString)% (\(entries))"
            }.joined(separator: "; ")
            lines.append("- \(c.displayCode): \(els.isEmpty ? "no elements yet" : els)")
        }
        return lines.joined(separator: "\n")
    }

    /// nil when the model isn't available, fails, or takes longer than `timeout`.
    static func read(_ message: String, context: String, timeout: Duration = .seconds(20)) async -> Reply? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *), isAvailable {
            return await withTaskGroup(of: Reply?.self) { group in
                group.addTask {
                    do {
                        return try await ModelAssistant.read(message, context: context)
                    } catch {
                        log.error("Assistant model failed: \(String(describing: error), privacy: .public)")
                        return nil
                    }
                }
                group.addTask {
                    try? await Task.sleep(for: timeout)
                    return nil
                }
                let first = await group.next() ?? nil
                group.cancelAll()
                return first
            }
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
private enum ModelAssistant {

    @Generable
    enum Kind {
        case logScore, setLetterGrade, setDate, setStatus, addElement, setWeight, setRule, createCourse
    }

    @Generable
    struct Action {
        @Guide(description: "logScore: a score was received. setLetterGrade: a final letter grade. setDate: when something takes place or is due. setStatus: studying / submitted / done. addElement: a new graded part of a course. setWeight: a percentage. setRule: best N of M, a minimum to pass, or bonus. createCourse: a course that isn't in the list yet.")
        var kind: Kind
        @Guide(description: "Course code from the list, e.g. CENG213")
        var courseCode: String
        @Guide(description: "Graded part as the student calls it: Midterm, Final, Quiz, Homework, Lab, or a name like Term Project. Empty if not needed.")
        var element: String
        @Guide(description: "Which one, counting from 1, e.g. 2 for Midterm 2 or HW2. 0 if not said.")
        var number: Int
        @Guide(description: "Score received. -1 if none.")
        var score: Double
        @Guide(description: "Percentage of the course grade. -1 if none.")
        var weight: Double
        @Guide(description: "Date exactly as the student wrote it, e.g. 16 November or next Friday. Empty if none.")
        var date: String
        @Guide(description: "Letter grade such as AA, BA, BB, CB, CC, DC, DD, FD, FF, NA or S. Empty if none.")
        var letter: String
        @Guide(description: "studying, submitted, done or notStarted. Empty if none.")
        var status: String
        @Guide(description: "How many of the lowest scores are dropped, e.g. 1 for best 3 of 4. -1 if not said.")
        var dropLowest: Int
        @Guide(description: "Minimum score needed in this part to pass. -1 if not said.")
        var minimumScore: Double
        @Guide(description: "True only for bonus or extra credit.")
        var isBonus: Bool
        @Guide(description: "How many of them there are, e.g. 4 for four quizzes. 0 if not said.")
        var count: Int
        @Guide(description: "Course title, only for createCourse. Empty otherwise.")
        var courseName: String
        @Guide(description: "Credits, only for createCourse. 0 if not said.")
        var credits: Double
    }

    @Generable
    struct Reply {
        @Guide(description: "One short, friendly sentence saying what will be entered, or a question if the request is unclear.")
        var message: String
        @Guide(description: "The data to enter. Empty if the request is unclear or isn't about entering course data.")
        var actions: [Action]
    }

    static func read(_ message: String, context: String) async throws -> AssistantAI.Reply {
        let session = LanguageModelSession(instructions: """
            You help a university student enter data into their grade tracker app: scores, letter grades, \
            dates, statuses, graded parts of a course with their weights, grading rules, and new courses. \
            You only enter data; you don't give advice or answer other questions. \
            Use the course codes from the list. Only include what the student actually said; never invent \
            scores, dates or weights. If something needed is missing, ask in the message and return no actions.

            \(context)
            """)
        let r = try await session.respond(to: message, generating: Reply.self).content
        // With nothing to enter, only keep the model's words if it's asking something.
        let text = r.actions.isEmpty && !r.message.contains("?") ? AssistantAI.helpText : r.message
        return AssistantAI.Reply(message: text, commands: r.actions.map { a in
            AssistantCommand(
                kind: AssistantCommand.Kind(rawValue: String(describing: a.kind)) ?? .logScore,
                courseCode: a.courseCode, element: a.element, number: max(a.number, 0),
                score: a.score >= 0 ? a.score : nil, weight: a.weight >= 0 ? a.weight : nil,
                date: a.date, letter: a.letter, status: a.status,
                dropLowest: a.dropLowest >= 0 ? a.dropLowest : nil,
                minimumScore: a.minimumScore >= 0 ? a.minimumScore : nil,
                isBonus: a.isBonus, count: max(a.count, 0),
                courseName: a.courseName, credits: a.credits > 0 ? a.credits : nil)
        })
    }
}
#endif
