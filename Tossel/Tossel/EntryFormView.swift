//
//  EntryFormView.swift
//  Tossel
//
//  Edit a single grade entry: score, study status and date.
//

import SwiftUI
import SwiftData

struct EntryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var entry: GradeEntry

    @State private var scoreText: String
    @State private var date: Date
    @State private var status: StudyStatus

    /// Fields start from the entry itself. (Loading them in onAppear left the
    /// date picker on today, so Save could silently move a deadline.)
    init(entry: GradeEntry) {
        self.entry = entry
        _scoreText = State(initialValue: entry.score?.trimmedString ?? "")
        _date = State(initialValue: entry.dueDate ?? .now)
        _status = State(initialValue: entry.status)
    }

    private var title: String {
        guard let element = entry.element else { return "Entry" }
        return element.label(for: entry)
    }

    var body: some View {
        PopSheet(title: title, onSave: save) {
            PopFormSection("Score") {
                PopFormRow(title: "Score") {
                    TextField("—", text: $scoreText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .popFieldText()
                        .padding(.horizontal, 12)
                        .frame(width: 100, height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.chip))
                }
            }

            PopFormSection("Status & date") {
                PopChipPicker(options: StudyStatus.allCases, selection: $status,
                              title: { $0.rawValue })
                PopRowDivider()
                PopFormRow(title: "Date") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                        .labelsHidden()
                }
            }
        }
    }

    private func save() {
        let cleaned = scoreText.replacingOccurrences(of: ",", with: ".")
        entry.score = cleaned.isEmpty ? nil : Double(cleaned).map { max(0, min(100, $0)) }
        // Midnight local time — prevents date shifting when grouping by startOfDay
        entry.dueDate = Calendar.current.startOfDay(for: date)
        entry.status = status
        dismiss()
    }
}
