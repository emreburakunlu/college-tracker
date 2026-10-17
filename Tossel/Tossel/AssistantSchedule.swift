//
//  AssistantSchedule.swift
//  Tossel
//
//  A screenshot of a course calendar ("6-Oct-2026 23:55 · Teams · Project
//  Charter Submission (will be graded)") is a list of dates, not a grading
//  breakdown. This reads the dated rows from the recognized text and matches
//  each milestone to an entry the course already has (by name), so the dates
//  can be filled in. It never creates entries.
//

import Foundation
import SwiftData

enum ScheduleReader {

    struct Row {
        var date: Date
        var milestone: String
        var tokens: Set<String>
        /// The year was changed because the table is in date order (e.g. a typo'd "2026" after December 2026).
        var yearFixed = false

        /// "(will be graded)" in the table.
        var graded: Bool {
            let m = milestone.lowercased()
            return m.contains("will be graded") && !m.contains("not be graded")
        }
    }

    private static let months = ["jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
                                 "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12]

    private static let dateRegex = try! NSRegularExpression(
        pattern: #"(\d{1,2})[-./ ]([A-Za-z]{3})[A-Za-z]*[-./ ](\d{4})(?:\s+(\d{1,2})[:.](\d{2}))?"#)

    private static let locationWords: Set<String> = ["teams", "tba", "tbd", "-", "–", "—", "online", "zoom"]

    private static func isLocation(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespaces).lowercased()
        if t.isEmpty || locationWords.contains(t) { return true }
        // "D5", "D2-D3-D5", "B-101"
        return t.range(of: #"^[a-z]{1,2}-?\d{1,3}([-, ]+[a-z]{0,2}-?\d{1,3})*$"#, options: .regularExpression) != nil
    }

    /// Dated rows in reading order. A date starts a row; its milestone is the first
    /// following line that isn't a room or platform name (or the rest of the same line).
    static func rows(in pages: [String]) -> [Row] {
        let lines = pages.flatMap { $0.components(separatedBy: .newlines) }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        var rows: [Row] = []
        var i = 0
        while i < lines.count {
            let line = lines[i]
            let range = NSRange(line.startIndex..., in: line)
            guard let match = dateRegex.firstMatch(in: line, range: range),
                  let date = date(from: match, in: line) else { i += 1; continue }
            // Row-merged text: "6-Oct-2026 23:55 | Teams | Project Charter Submission (will be graded)".
            var rest = (line as NSString).replacingCharacters(in: match.range, with: "")
                .components(separatedBy: "|")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !isLocation($0) }
                .joined(separator: " ")
            var j = i + 1
            // Column-by-column text (a PDF's text layer): the next lines that aren't rooms.
            while rest.isEmpty && j < lines.count {
                if dateRegex.firstMatch(in: lines[j], range: NSRange(lines[j].startIndex..., in: lines[j])) != nil { break }
                if !isLocation(lines[j]) { rest = lines[j] }
                j += 1
            }
            if let milestone = milestoneText(rest) {
                rows.append(Row(date: date, milestone: milestone, tokens: tokens(milestone)))
            }
            i += 1
        }
        // The table is in date order, so a date months before its predecessor has a mistyped year.
        let calendar = Calendar.current
        for index in rows.indices.dropFirst() {
            let previous = rows[index - 1].date
            let current = rows[index].date
            if current < previous.addingTimeInterval(-60 * 86_400),
               let bumped = calendar.date(byAdding: .year, value: 1, to: current), bumped >= previous {
                rows[index].date = bumped
                rows[index].yearFixed = true
            }
        }
        return rows
    }

    private static func milestoneText(_ raw: String) -> String? {
        var text = raw
        // Drop a leading room/platform word on the same line ("Teams Project Charter …").
        for word in ["Teams", "TBA", "Online"] where text.hasPrefix(word + " ") {
            text = String(text.dropFirst(word.count + 1))
        }
        text = text.trimmingCharacters(in: .whitespaces)
        return text.isEmpty || isLocation(text) ? nil : text
    }

    private static func date(from match: NSTextCheckingResult, in line: String) -> Date? {
        func group(_ i: Int) -> String? {
            guard match.range(at: i).location != NSNotFound, let r = Range(match.range(at: i), in: line) else { return nil }
            return String(line[r])
        }
        guard let d = group(1).flatMap(Int.init), let m = group(2).flatMap({ months[$0.lowercased()] }),
              let y = group(3).flatMap(Int.init) else { return nil }
        var parts = DateComponents(year: y, month: m, day: d)
        parts.hour = group(4).flatMap(Int.init) ?? 12
        parts.minute = group(5).flatMap(Int.init) ?? 0
        return Calendar.current.date(from: parts)
    }

    // MARK: - Matching

    /// Filler, plus words every deliverable has ("SRS Review" is both the report and the meeting);
    /// distinguishing words like "draft" and "updated" are kept.
    private static let noise: Set<String> = ["will", "be", "graded", "not", "the", "of", "and", "a", "to", "for", "in",
                                             "submission", "report", "meeting", "discussion"]

    static func tokens(_ text: String) -> Set<String> {
        var t = text.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
        t = SyllabusImport.fold(t)
        var set = Set(t.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty && !noise.contains($0) })
        // "Exam" on its own is the final; elsewhere it's just the word "exam".
        let hadExam = set.contains("exam") || set.contains("exams")
        set.subtract(["exam", "exams"])
        if hadExam && set.isEmpty { set = ["final"] }
        return set
    }

    struct Match {
        var entry: GradeEntry
        var element: GradeElement
        var row: Row
    }

    /// One milestone per entry, best name overlap first; weak overlaps are ignored.
    static func match(_ rows: [Row], to course: Course) -> (matches: [Match], unmatched: [Row]) {
        struct Candidate { var entry: GradeEntry; var element: GradeElement; var rowIndex: Int; var score: Double }
        var candidates: [Candidate] = []
        for element in course.elements {
            for entry in element.sortedEntries {
                let label = element.label(for: entry)
                let e = tokens(label).union(tokens(element.displayName))
                guard !e.isEmpty else { continue }
                for (index, row) in rows.enumerated() {
                    let overlap = Double(e.intersection(row.tokens).count)
                    let score = overlap / Double(e.union(row.tokens).count) + (row.graded ? 0.05 : 0)
                    if score >= 0.5 { candidates.append(Candidate(entry: entry, element: element, rowIndex: index, score: score)) }
                }
            }
        }
        var usedEntries = Set<PersistentIdentifier>(), usedRows = Set<Int>()
        var matches: [Match] = []
        for c in candidates.sorted(by: { $0.score > $1.score }) {
            guard !usedEntries.contains(c.entry.persistentModelID), !usedRows.contains(c.rowIndex) else { continue }
            usedEntries.insert(c.entry.persistentModelID)
            usedRows.insert(c.rowIndex)
            matches.append(Match(entry: c.entry, element: c.element, row: rows[c.rowIndex]))
        }
        // Entries with no names of their own ("SRS 1", "SRS 2"): the element's name picks the rows
        // that belong to it, and they fill its entries in date order.
        for element in course.elements {
            let name = tokens(element.displayName)
            let open = element.sortedEntries.filter {
                ($0.customLabel ?? "").isEmpty && !usedEntries.contains($0.persistentModelID)
            }
            guard !name.isEmpty, element.entries.count > 1, !open.isEmpty else { continue }
            let free = rows.enumerated().filter { !usedRows.contains($0.offset) && name.isSubset(of: $0.element.tokens) }
                .sorted { $0.element.date < $1.element.date }
            for (entry, item) in zip(open, free) {
                usedEntries.insert(entry.persistentModelID)
                usedRows.insert(item.offset)
                matches.append(Match(entry: entry, element: element, row: item.element))
            }
        }
        let unmatched = rows.enumerated().filter { !usedRows.contains($0.offset) }.map(\.element)
        return (matches, unmatched)
    }
}
