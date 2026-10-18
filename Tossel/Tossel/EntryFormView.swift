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

    @State private var nameText: String
    @State private var scoreText: String
    @State private var hasDate: Bool
    @State private var justAddedDate = false
    @State private var date: Date
    @State private var status: StudyStatus

    /// Fields start from the entry itself. (Loading them in onAppear left the
    /// date picker on today, so Save could silently move a deadline.)
    init(entry: GradeEntry) {
        self.entry = entry
        _nameText = State(initialValue: entry.customLabel ?? (entry.element?.label(for: entry) ?? ""))
        _hasDate = State(initialValue: entry.dueDate != nil)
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
            PopFormSection("Name") {
                TextField("Name", text: $nameText)
                    .textInputAutocapitalization(.words)
                    .popFieldText()
                    .popFieldBox()
            }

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
                    if hasDate {
                        HStack(spacing: 4) {
                            PopDateChip(date: $date, openOnAppear: justAddedDate)
                            Button { hasDate = false } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Theme.muted)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove date")
                        }
                    } else {
                        Button { hasDate = true; justAddedDate = true } label: {
                            PopOutlinePill(title: "Add date", systemImage: "calendar.badge.plus")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func save() {
        let cleaned = scoreText.replacingOccurrences(of: ",", with: ".")
        // Direct-sum courses use raw point values that need no 0–100 cap.
        let ceiling = (entry.element?.course?.usesDirectSum ?? false) ? 1000.0 : 100.0
        entry.score = cleaned.isEmpty ? nil : Double(cleaned).map { max(0, min(ceiling, $0)) }
        let trimmed = nameText.trimmingCharacters(in: .whitespaces)
        let auto = entry.element?.label(for: entry) ?? ""
        entry.customLabel = (trimmed.isEmpty || trimmed == auto) ? nil : nameText
        // Midnight local time — prevents date shifting when grouping by startOfDay
        entry.dueDate = hasDate ? Calendar.current.startOfDay(for: date) : nil
        entry.status = status
        dismiss()
    }
}
