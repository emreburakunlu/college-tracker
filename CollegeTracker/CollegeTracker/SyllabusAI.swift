//
//  SyllabusAI.swift
//  CollegeTracker
//
//  Reads a syllabus's text into a `SyllabusImport.RawCourse`.
//
//  On iOS 26 devices with Apple Intelligence it uses Apple's on-device
//  language model (Foundation Models) with guided generation, so the answer
//  always has the exact shape below. Nothing leaves the phone.
//  Everywhere else it falls back to a simple pattern parser that finds the
//  course code and the "Midterm … 30%" lines; the course form then lets the
//  person fill in the rest.
//

import Foundation
import os
#if canImport(FoundationModels)
import FoundationModels
#endif

enum SyllabusAI {

    private static let log = Logger(subsystem: "com.emre.CollegeTracker", category: "SyllabusAI")

    enum Availability: Equatable {
        case available
        /// Apple Intelligence is off in Settings.
        case turnedOff
        /// The model is still downloading.
        case notReady
        /// Older iPhone or older iOS.
        case unsupported

        var explanation: String {
            switch self {
            case .available:  return "Read on your iPhone with Apple Intelligence. Nothing is uploaded."
            case .turnedOff:  return "Turn on Apple Intelligence in iOS Settings for smarter reading. For now a simple reader will pick out what it can."
            case .notReady:   return "Apple Intelligence is still getting ready. For now a simple reader will pick out what it can."
            case .unsupported: return "This iPhone can't run Apple Intelligence, so a simple reader picks out the course code and grade weights."
            }
        }
    }

    static var availability: Availability {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return .available
            case .unavailable(.appleIntelligenceNotEnabled): return .turnedOff
            case .unavailable(.modelNotReady): return .notReady
            default: return .unsupported
            }
        }
        #endif
        return .unsupported
    }

    struct Result {
        var raw: SyllabusImport.RawCourse
        var readByModel: Bool
        /// The text the reading was based on (used to verify dates and names).
        var sourceText: String
        /// Set when the model was available but failed, so the person knows why.
        var modelFailure: String? = nil
    }

    /// Reads `pages` with the model when possible, otherwise with the fallback.
    static func read(pages: [String]) async -> Result {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *), availability == .available {
            let full = pages.joined(separator: "\n")
            var failure: Error?
            // Long syllabi can overflow the model's context, so on any error
            // try once more with less text before falling back.
            for limit in [6_000, 3_500] {
                let text = SyllabusReader.relevantText(pages, limit: limit)
                do {
                    var raw = try await ModelReader.read(text)
                    raw.components = crossChecked(raw.components, fallback: FallbackReader.read(full).components)
                    return Result(raw: raw, readByModel: true, sourceText: full)
                } catch {
                    failure = error
                    log.error("Syllabus model reading failed (limit \(limit)): \(String(describing: error), privacy: .public)")
                }
            }
            return Result(raw: FallbackReader.read(full), readByModel: false, sourceText: full,
                          modelFailure: failure.map { String(describing: $0) })
        }
        #endif
        let text = pages.joined(separator: "\n")
        return Result(raw: FallbackReader.read(text), readByModel: false, sourceText: text)
    }

    /// The model sometimes reads a component's description lines as extra
    /// components. When its weights don't add up to 100 but the plain
    /// "Name … NN%" reading does, trust the plain reading's breakdown.
    static func crossChecked(_ model: [SyllabusImport.RawComponent],
                             fallback: [SyllabusImport.RawComponent]) -> [SyllabusImport.RawComponent] {
        func total(_ c: [SyllabusImport.RawComponent]) -> Double { c.reduce(0) { $0 + $1.weight } }
        let modelOK = abs(total(model) - 100) < 0.5
        let fallbackOK = abs(total(fallback) - 100) < 0.5
        guard !modelOK, fallbackOK else { return model }
        // Keep the model's dates and counts where the names agree.
        return fallback.map { f in
            guard let m = model.first(where: { SyllabusImport.fold($0.name) == SyllabusImport.fold(f.name) }) else { return f }
            var merged = f
            merged.count = m.count
            merged.dates = m.dates
            return merged
        }
    }
}

// MARK: - On-device model

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
private enum ModelReader {

    @Generable
    enum Kind {
        case midtermExam, finalExam, quiz, homework, lab, project, presentation, other
    }

    @Generable
    struct Component {
        @Guide(description: "Name exactly as written in the syllabus, e.g. Midterm Exam or Research Take-Home")
        var name: String
        @Guide(description: "Share of the course grade in percent, 0-100")
        var weight: Double
        var kind: Kind
        @Guide(description: "How many separate instances share this weight, e.g. 2 for two midterms. Usually 1.", .range(1...20))
        var count: Int
        @Guide(description: "Dates written in the text for this component, copied exactly as they appear (e.g. 23.03.2027). Leave empty when only a week number or no date is given. Never guess.")
        var dates: [String]
    }

    @Generable
    struct Course {
        @Guide(description: "Course code with no spaces, e.g. CENG463")
        var code: String
        @Guide(description: "Course title without the code")
        var name: String
        @Guide(description: "Instructor's name without academic titles such as Prof. Dr.; empty if not given")
        var instructor: String
        @Guide(description: "Credits if the syllabus states them, otherwise 0")
        var credits: Double
        @Guide(description: "Term as written, e.g. Fall 2026-2027; empty if not given")
        var term: String
        @Guide(description: "Every graded component listed in the grading or evaluation section")
        var components: [Component]
    }

    static func read(_ text: String) async throws -> SyllabusImport.RawCourse {
        let session = LanguageModelSession(instructions: """
            You read university course syllabi and extract the course details and how the course is graded. \
            Only use information that is in the text. Weights are percentages of the final grade. \
            In a grading section each percentage belongs to exactly one component: the component's name is the \
            short title written next to that percentage, and the lines under it are only a description, not \
            separate components. The weights normally add up to 100. \
            Do not invent dates: a date is only allowed if it is written in the text for that specific graded item.
            """)
        let response = try await session.respond(to: "Syllabus text:\n\n\(text)",
                                                 generating: Course.self)
        let c = response.content
        return SyllabusImport.RawCourse(
            code: c.code, name: c.name, instructor: c.instructor, credits: c.credits, term: c.term,
            components: c.components.map {
                SyllabusImport.RawComponent(name: $0.name, weight: $0.weight, kind: $0.kind.importKind,
                                            count: $0.count, dates: $0.dates)
            })
    }
}

@available(iOS 26.0, macOS 26.0, *)
private extension ModelReader.Kind {
    var importKind: SyllabusImport.ComponentKind {
        switch self {
        case .midtermExam:  return .midtermExam
        case .finalExam:    return .finalExam
        case .quiz:         return .quiz
        case .homework:     return .homework
        case .lab:          return .lab
        case .project:      return .project
        case .presentation: return .presentation
        case .other:        return .other
        }
    }
}
#endif

// MARK: - Fallback

/// No model: find the course code, a title next to it, and lines with a percentage.
enum FallbackReader {

    static func read(_ text: String) -> SyllabusImport.RawCourse {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // "CENG 463 – Introduction to Machine Learning"
        var code = "", name = ""
        let codePattern = try? NSRegularExpression(pattern: #"\b([A-Z]{2,5})\s?(\d{3}[A-Z]?)\b"#)
        for line in lines.prefix(40) {
            let ns = line as NSString
            guard let m = codePattern?.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { continue }
            code = ns.substring(with: m.range(at: 1)) + ns.substring(with: m.range(at: 2))
            let rest = ns.substring(from: m.range.location + m.range.length)
                .trimmingCharacters(in: CharacterSet(charactersIn: " –-:|"))
            if rest.count > 3 { name = rest.components(separatedBy: "  ").first ?? rest }
            break
        }

        // "Midterm Exam 30%" on one line, or "Midterm Exam" then "30%" on the next.
        var components: [SyllabusImport.RawComponent] = []
        let percent = try? NSRegularExpression(pattern: #"(\d{1,3}(?:[.,]\d+)?)\s?%"#)
        for (i, line) in lines.enumerated() {
            let ns = line as NSString
            guard let m = percent?.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
                  let weight = Double(ns.substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: ".")),
                  weight > 0, weight <= 100 else { continue }
            var label = ns.replacingCharacters(in: m.range, with: "")
                .trimmingCharacters(in: CharacterSet(charactersIn: " :–-|()"))
            if label.count < 3, i > 0 { label = lines[i - 1] }
            guard label.count >= 3, label.count <= 60 else { continue }
            components.append(.init(name: label, weight: weight, kind: kind(of: label), count: 1, dates: []))
        }

        return .init(code: code, name: name, instructor: "", credits: 0, term: "", components: components)
    }

    static func kind(of name: String) -> SyllabusImport.ComponentKind {
        let n = SyllabusImport.fold(name)
        if n.contains("midterm") || n.contains("vize") || n.contains("ara sinav") { return .midtermExam }
        if n.contains("final") { return .finalExam }
        if n.contains("quiz") { return .quiz }
        if n.contains("lab") { return .lab }
        if n.contains("project") || n.contains("proje") { return .project }
        if n.contains("presentation") || n.contains("sunum") { return .presentation }
        if n.contains("homework") || n.contains("assignment") || n.contains("odev") || n.contains("take-home") { return .homework }
        return .other
    }
}
