//
//  SyllabusImport.swift
//  CollegeTracker
//
//  Turns what was read from a syllabus (by the on-device model, the
//  assistant, or the simple fallback parser) into a course draft the
//  course form can show.
//
//  The model's answer is never trusted as-is. This file:
//    • maps components onto the five standard element types, and anything
//      else (projects, presentations, attendance…) onto custom elements
//      with the syllabus's own name — weights stay exactly as written;
//    • merges repeated parts ("Midterm 1 20%" + "Midterm 2 20%") into one
//      element, giving each its own % when the parts differ;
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
        /// "Best 3 of 4" → 1.
        var dropLowest: Int = 0
        /// "At least 40 on the final" → 40.
        var minimumScore: Double = 0
        var isBonus: Bool = false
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
        /// This entry's own % of the course, when parts differ ("HW1 5%").
        var weight: Double? = nil
    }

    struct ElementDraft: Equatable {
        var category: GradeCategory
        /// Name for a `.custom` element.
        var customName: String? = nil
        var customIcon: String? = nil
        var weight: Double
        var entries: [EntryDraft]
        /// The syllabus's name for this component.
        var sourceName: String
        // Rules; nil = leave as it is.
        var dropLowest: Int? = nil
        var minimumScore: Double? = nil
        var isBonus: Bool? = nil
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
        /// A full grading breakdown (syllabus) rather than a single change
        /// (assistant) — only then are elements it doesn't mention pointed out.
        var replacesGrading: Bool = true
    }

    // MARK: - Build

    static func draft(from raw: RawCourse, sourceText: String,
                      sourceDescription: String, readByModel: Bool) -> CourseDraft {
        var notes: [String] = []

        // Components with no usable weight can't be graded; drop them but say so.
        let components = raw.components.filter { $0.weight > 0 && $0.weight <= 100 }
        let dropped = raw.components.count - components.count
        if dropped > 0 {
            notes.append("Skipped \(dropped) item\(dropped == 1 ? "" : "s") without a clear percentage.")
        }

        var undated: [String] = []
        var elements: [ElementDraft] = []
        for group in grouped(components) {
            let element = makeElement(group, sourceText: sourceText)
            if element.entries.allSatisfy({ $0.date == nil }) { undated.append(element.sourceName) }
            elements.append(element)
        }

        if !undated.isEmpty {
            notes.append("No exact date in the syllabus for \(undated.joined(separator: ", ")) — add dates when you know them.")
        }

        elements.sort { $0.category.order < $1.category.order }
        let total = elements.filter { $0.isBonus != true }.reduce(0) { $0 + $1.weight }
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

    // MARK: - Grouping

    /// Standard kinds group by kind ("Midterm 1" + "Midterm 2"); everything
    /// else groups by name, so "Paper Presentation" and "Term Project" stay
    /// separate custom elements. Bonus items always stand alone.
    static func grouped(_ components: [RawComponent]) -> [[RawComponent]] {
        var groups: [[RawComponent]] = []
        var keys: [String] = []
        for c in components {
            let key: String
            if c.isBonus {
                key = "bonus:\(fold(c.name))"
            } else if natural(c.kind) != nil {
                key = "kind:\(c.kind.rawValue)"
            } else {
                key = "name:\(fold(stripNumber(c.name)))"
            }
            if let i = keys.firstIndex(of: key) {
                groups[i].append(c)
            } else {
                keys.append(key)
                groups.append([c])
            }
        }
        return groups
    }

    private static func makeElement(_ parts: [RawComponent], sourceText: String) -> ElementDraft {
        let first = parts[0]
        let category = first.isBonus ? .custom : (natural(first.kind) ?? .custom)
        let baseName = cleanName(parts.count > 1 ? commonName(parts.map(\.name)) : first.name)

        // One entry per instance; each part's weight is split over its instances.
        var entries: [EntryDraft] = []
        var perEntry: [Double] = []
        for part in parts {
            let count = max(1, min(part.count, 20))
            let dates = verifiedDates(part.dates, for: part, in: sourceText)
            for i in 0..<count {
                let label: String?
                if parts.count > 1 {
                    label = nameMatches(part.name, category: category) ? nil : cleanName(part.name)
                } else if category == .custom || !nameMatches(part.name, category: category) {
                    label = count > 1 ? "\(cleanName(part.name)) \(i + 1)" : (category == .custom ? nil : cleanName(part.name))
                } else {
                    label = nil
                }
                entries.append(EntryDraft(label: label, date: i < dates.count ? dates[i] : nil))
                perEntry.append(part.weight / Double(count))
            }
        }
        // Parts worth different amounts → each entry gets its own %.
        if let firstShare = perEntry.first, perEntry.contains(where: { abs($0 - firstShare) > 0.01 }) {
            for i in entries.indices { entries[i].weight = perEntry[i] }
        }

        let drop = parts.map(\.dropLowest).max() ?? 0
        let minimum = parts.map(\.minimumScore).max() ?? 0
        return ElementDraft(
            category: category,
            customName: category == .custom ? baseName : nil,
            customIcon: category == .custom ? icon(for: first) : nil,
            weight: parts.reduce(0) { $0 + $1.weight },
            entries: entries,
            sourceName: baseName,
            dropLowest: drop > 0 ? drop : nil,
            minimumScore: minimum > 0 ? minimum : nil,
            isBonus: first.isBonus ? true : nil)
    }

    private static func icon(for c: RawComponent) -> String {
        if c.isBonus { return "star" }
        switch c.kind {
        case .project:      return "hammer"
        case .presentation: return "person.wave.2"
        default:
            let n = fold(c.name)
            if n.contains("attendance") || n.contains("participation") || n.contains("devam") { return "checklist" }
            if n.contains("report") || n.contains("paper") || n.contains("essay") { return "doc.richtext" }
            return "star"
        }
    }

    /// ["Midterm 1", "Midterm 2"] → "Midterm".
    private static func commonName(_ names: [String]) -> String {
        let stripped = names.map(stripNumber)
        return Set(stripped.map(fold)).count == 1 ? stripped[0] : names[0]
    }

    private static func stripNumber(_ name: String) -> String {
        name.trimmingCharacters(in: .decimalDigits.union(.whitespaces).union(CharacterSet(charactersIn: "#-")))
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

    /// "Midterm Exam", "Quizzes", "Midterm 2" under their own element need no
    /// custom label; "Research Take-Home" under Homework does.
    private static func nameMatches(_ name: String, category: GradeCategory) -> Bool {
        let n = fold(stripNumber(name))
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
