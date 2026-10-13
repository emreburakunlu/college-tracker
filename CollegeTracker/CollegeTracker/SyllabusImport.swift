//
//  SyllabusImport.swift
//  CollegeTracker
//
//  Turns what was read from a syllabus (by the on-device model, or by the
//  simple fallback parser) into a course draft the course form can show.
//
//  The model's answer is never trusted as-is. This file:
//    • maps each graded component onto the app's five element types,
//      giving the leftovers (projects, presentations) a free slot and a
//      note saying so — weights stay exactly as the syllabus states;
//    • keeps a date only if it is written in the syllabus on a line that
//      mentions that component (models like to borrow the first date they see);
//    • takes names from the syllabus's own spelling (keeps "ğ", drops "Prof. Dr.").
//
//  Nothing here saves anything: the course form shows the draft and the
//  person decides.
//

import Foundation

enum SyllabusImport {

    // MARK: - Raw reading (model or fallback output)

    enum ComponentKind: String, CaseIterable {
        case midtermExam, finalExam, quiz, homework, lab, project, presentation, other
    }

    struct RawComponent {
        var name: String
        var weight: Double
        var kind: ComponentKind
        var count: Int
        var dates: [String]
    }

    struct RawCourse {
        var code: String
        var name: String
        var instructor: String
        var credits: Double
        var term: String
        var components: [RawComponent]
    }

    // MARK: - Draft handed to the course form

    struct EntryDraft: Equatable {
        /// Shown instead of the auto label ("Research Take-Home"); nil = auto.
        var label: String?
        var date: Date?
    }

    struct ElementDraft: Equatable {
        var category: GradeCategory
        var weight: Double
        var entries: [EntryDraft]
        /// The syllabus's name for this component.
        var sourceName: String
    }

    struct CourseDraft {
        var code: String
        var name: String
        var instructor: String
        var credits: Double?
        var term: String
        var elements: [ElementDraft]
        /// Things the person should check, in plain words.
        var notes: [String]
        /// "CENG463_lecture01.pdf" or "2 screenshots".
        var sourceDescription: String
        /// Whether the on-device model read it (false = simple fallback parser).
        var readByModel: Bool
    }

    // MARK: - Build

    static func draft(from raw: RawCourse, sourceText: String,
                      sourceDescription: String, readByModel: Bool) -> CourseDraft {
        var notes: [String] = []

        // Components with no usable weight can't be graded; drop them but say so.
        var components = raw.components.filter { $0.weight > 0 && $0.weight <= 100 }
        let dropped = raw.components.count - components.count
        if dropped > 0 {
            notes.append("Skipped \(dropped) item\(dropped == 1 ? "" : "s") without a clear percentage.")
        }
        components = mergingEqualParts(components)
        // Biggest first, so the main assessments get the obvious slots.
        components.sort { $0.weight > $1.weight }

        var undated: [String] = []
        var used = Set<GradeCategory>()
        var elements: [ElementDraft] = []
        var overflow: [RawComponent] = []

        for component in components {
            guard let category = slot(for: component, used: used) else {
                overflow.append(component)
                continue
            }
            used.insert(category)

            let count = max(1, min(component.count, 20))
            let dates = verifiedDates(component.dates, for: component, in: sourceText)
            let wantsLabel = !nameMatches(component.name, category: category)
            let entries: [EntryDraft] = (0..<count).map { i in
                var label: String? = nil
                if wantsLabel {
                    label = count > 1 ? "\(cleanName(component.name)) \(i + 1)" : cleanName(component.name)
                }
                return EntryDraft(label: label, date: i < dates.count ? dates[i] : nil)
            }
            elements.append(ElementDraft(category: category,
                                         weight: component.weight,
                                         entries: entries,
                                         sourceName: cleanName(component.name)))

            if category != natural(component.kind) {
                notes.append("“\(cleanName(component.name))” (\(component.weight.trimmedString)%) is kept under \(category.rawValue) — the app has five element types.")
            }
            if dates.isEmpty { undated.append(cleanName(component.name)) }
        }

        if !overflow.isEmpty {
            let names = overflow.map { "\(cleanName($0.name)) (\($0.weight.trimmedString)%)" }.joined(separator: ", ")
            notes.append("No free element left for \(names). Add the weight to a related element by hand.")
        }

        if !undated.isEmpty {
            notes.append("No exact date in the syllabus for \(undated.joined(separator: ", ")) — add dates when you know them.")
        }

        elements.sort { $0.category.order < $1.category.order }
        let total = elements.reduce(0) { $0 + $1.weight }
        if !elements.isEmpty, abs(total - 100) >= 0.5 {
            notes.append("Weights add up to \(total.trimmedString)%, not 100% — check the grading section.")
        }
        if elements.isEmpty {
            notes.append("Couldn't find a grading breakdown. Add the elements by hand.")
        }

        let credits = raw.credits > 0 && raw.credits <= 30 ? raw.credits : nil
        if credits == nil { notes.append("Credits weren't in the syllabus.") }

        return CourseDraft(code: normalizedCode(raw.code),
                           name: raw.name.trimmingCharacters(in: .whitespacesAndNewlines),
                           instructor: normalizedPerson(raw.instructor, in: sourceText),
                           credits: credits,
                           term: raw.term.trimmingCharacters(in: .whitespacesAndNewlines),
                           elements: elements,
                           notes: notes,
                           sourceDescription: sourceDescription,
                           readByModel: readByModel)
    }

    /// "Midterm 1 (20%)" + "Midterm 2 (20%)" → one Midterm worth 40% with two
    /// entries. The app averages an element's entries, which is exact when
    /// the parts are worth the same. Unequal parts stay separate.
    static func mergingEqualParts(_ components: [RawComponent]) -> [RawComponent] {
        var result: [RawComponent] = []
        var handled = Set<Int>()
        for (i, c) in components.enumerated() where !handled.contains(i) {
            guard natural(c.kind) != nil else { result.append(c); continue }
            let group = components.indices.filter {
                !handled.contains($0) && components[$0].kind == c.kind
            }
            let perEntry = group.map { components[$0].weight / Double(max(components[$0].count, 1)) }
            guard group.count > 1, perEntry.allSatisfy({ abs($0 - perEntry[0]) < 0.01 }) else {
                handled.insert(i)
                result.append(c)
                continue
            }
            group.forEach { handled.insert($0) }
            let parts = group.map { components[$0] }
            result.append(RawComponent(
                name: commonName(parts.map(\.name)),
                weight: parts.reduce(0) { $0 + $1.weight },
                kind: c.kind,
                count: parts.reduce(0) { $0 + max($1.count, 1) },
                dates: parts.flatMap(\.dates)))
        }
        return result
    }

    /// ["Midterm 1", "Midterm 2"] → "Midterm".
    private static func commonName(_ names: [String]) -> String {
        let stripped = names.map { $0.trimmingCharacters(in: .decimalDigits.union(.whitespaces)) }
        return Set(stripped.map(fold)).count == 1 ? stripped[0] : names[0]
    }

    // MARK: - Category mapping

    static func natural(_ kind: ComponentKind) -> GradeCategory? {
        switch kind {
        case .midtermExam: return .midterm
        case .finalExam:   return .final
        case .quiz:        return .quiz
        case .homework:    return .homework
        case .lab:         return .lab
        case .project, .presentation, .other: return nil
        }
    }

    /// The natural category if it's free; otherwise the closest free one.
    private static func slot(for c: RawComponent, used: Set<GradeCategory>) -> GradeCategory? {
        let preference: [GradeCategory]
        switch c.kind {
        case .midtermExam:  preference = [.midterm, .quiz, .final, .homework, .lab]
        case .finalExam:    preference = [.final, .midterm, .homework, .lab, .quiz]
        case .quiz:         preference = [.quiz, .homework, .lab, .midterm, .final]
        case .homework:     preference = [.homework, .lab, .quiz, .final, .midterm]
        case .lab:          preference = [.lab, .homework, .quiz, .final, .midterm]
        // A term project is usually the closing assessment.
        case .project:      preference = [.final, .homework, .lab, .quiz, .midterm]
        case .presentation: preference = [.lab, .homework, .quiz, .final, .midterm]
        case .other:        preference = [.homework, .lab, .quiz, .final, .midterm]
        }
        return preference.first { !used.contains($0) }
    }

    /// "Midterm Exam", "Quizzes", "Midterm 2" under their own element need no
    /// custom label; "Research Take-Home" under Homework does.
    private static func nameMatches(_ name: String, category: GradeCategory) -> Bool {
        let n = fold(name).trimmingCharacters(in: .decimalDigits.union(.whitespaces))
        let c = fold(category.rawValue)
        return n.hasPrefix(c) && n.count <= c.count + 6
    }

    // MARK: - Dates

    /// Keeps a date only if it appears in the text on a line that mentions
    /// the component (its name or a word for its kind).
    static func verifiedDates(_ candidates: [String], for c: RawComponent, in text: String) -> [Date] {
        let lines = text.components(separatedBy: .newlines)
        let keys = keywords(for: c)
        var result: [Date] = []
        let cal = Calendar.current
        // Dates written on lines that mention this component.
        let supported = lines
            .filter { line in keys.contains { fold(line).contains($0) } }
            .flatMap(datesIn)
        for candidate in candidates {
            guard let date = parseDate(candidate) ?? datesIn(candidate).first else { continue }
            // Exact match, or the same day and month (the model sometimes gets the year wrong).
            let match = supported.first { cal.isDate($0, inSameDayAs: date) }
                ?? supported.first {
                    cal.component(.day, from: $0) == cal.component(.day, from: date)
                        && cal.component(.month, from: $0) == cal.component(.month, from: date)
                }
            if let match, !result.contains(where: { cal.isDate($0, inSameDayAs: match) }) {
                result.append(match)
            }
        }
        return result.sorted()
    }

    private static func keywords(for c: RawComponent) -> [String] {
        let stop: Set<String> = ["the", "and", "of", "exam", "exams", "group", "current", "research", "term", "in", "class"]
        var keys = fold(c.name).split(separator: " ").map(String.init).filter { $0.count > 3 && !stop.contains($0) }
        switch c.kind {
        case .midtermExam:  keys += ["midterm", "vize", "ara sinav"]
        case .finalExam:    keys += ["final"]
        case .quiz:         keys += ["quiz"]
        case .homework:     keys += ["homework", "assignment", "odev", "take-home", "take home"]
        case .lab:          keys += ["lab"]
        case .project:      keys += ["project", "proje"]
        case .presentation: keys += ["presentation", "sunum"]
        case .other:        break
        }
        return keys
    }

    private static let dateFormats = [
        "yyyy-MM-dd", "dd.MM.yyyy", "d.M.yyyy", "dd/MM/yyyy", "d/M/yyyy",
        "d MMM yyyy", "d MMMM yyyy", "MMM d, yyyy", "MMMM d, yyyy", "MMM d yyyy",
    ]

    static func parseDate(_ string: String) -> Date? {
        let s = string.trimmingCharacters(in: .whitespacesAndNewlines)
        for format in dateFormats {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = .current
            f.dateFormat = format
            f.isLenient = false
            if let d = f.date(from: s) { return Calendar.current.startOfDay(for: d) }
        }
        return nil
    }

    /// Every date written in a line, in any of the formats above.
    static func datesIn(_ line: String) -> [Date] {
        let patterns = [
            #"\b\d{4}-\d{2}-\d{2}\b"#,
            #"\b\d{1,2}[./]\d{1,2}[./]\d{4}\b"#,
            #"\b\d{1,2} [A-Z][a-z]{2,8} \d{4}\b"#,
            #"\b[A-Z][a-z]{2,8} \d{1,2},? \d{4}\b"#,
        ]
        var dates: [Date] = []
        for p in patterns {
            guard let re = try? NSRegularExpression(pattern: p) else { continue }
            let ns = line as NSString
            for m in re.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                if let d = parseDate(ns.substring(with: m.range)) { dates.append(d) }
            }
        }
        return dates
    }

    // MARK: - Names

    /// "CENG 463" / "ceng-463" → "CENG463".
    static func normalizedCode(_ code: String) -> String {
        code.uppercased().filter { $0.isLetter || $0.isNumber }
    }

    private static let titles: Set<String> = [
        "prof", "prof.", "dr", "dr.", "doç", "doç.", "doc", "doc.", "assoc", "assoc.", "asst", "asst.",
        "assist", "assist.", "öğr", "öğr.", "üyesi", "gör", "gör.", "instructor", "lecturer", "mr", "mr.",
        "ms", "ms.", "mrs", "mrs."
    ]

    /// Drops academic titles, restores the syllabus's spelling (the model
    /// sometimes strips "ğ"), and turns "ONAN" into "Onan".
    static func normalizedPerson(_ name: String, in text: String) -> String {
        var words = name.split(separator: " ").map(String.init)
            .filter { !titles.contains($0.lowercased()) && !$0.contains("@") }
        guard !words.isEmpty else { return "" }

        // Find the same words in the source, ignoring case and accents, and copy that spelling.
        let sourceWords = text.split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == "|" }).map(String.init)
        words = words.map { w in
            sourceWords.first { fold($0) == fold(w) } ?? w
        }
        let tr = Locale(identifier: "tr_TR")
        return words.map { w in
            guard w.count > 1, w == w.uppercased(with: tr), w.contains(where: \.isLetter) else { return w }
            return w.prefix(1) + w.dropFirst().lowercased(with: tr)
        }.joined(separator: " ")
    }

    static func cleanName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    /// Lowercased, accent-free, single-spaced — for comparing.
    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "ı", with: "i")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}
