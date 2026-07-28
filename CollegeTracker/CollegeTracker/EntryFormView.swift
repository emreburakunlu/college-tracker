//
//  EntryFormView.swift
//  CollegeTracker
//
//  Edit a single grade entry: score, study status and date.
//

import SwiftUI
import SwiftData

struct EntryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var entry: GradeEntry

    @State private var hasScore = false
    @State private var scoreText = ""
    @State private var date = Date()
    @State private var status: StudyStatus = .notStarted
    @State private var loaded = false

    private var title: String {
        guard let element = entry.element else { return "Entry" }
        return element.label(for: entry)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Score") {
                    Toggle("Graded", isOn: $hasScore.animation())
                    if hasScore {
                        HStack {
                            Text("Score")
                            Spacer()
                            TextField("0", text: $scoreText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 70)
                            Text("/100").foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Status & Date") {
                    Picker("Status", selection: $status) {
                        ForEach(StudyStatus.allCases) { s in
                            Label(s.rawValue, systemImage: s.systemImage).tag(s)
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let s = entry.score {
            hasScore = true
            scoreText = s.trimmedString
        }
        date = entry.dueDate ?? .now
        status = entry.status
    }

    private func save() {
        entry.score = hasScore
            ? max(0, min(100, Double(scoreText.replacingOccurrences(of: ",", with: ".")) ?? 0))
            : nil
        // Midnight local time — prevents date shifting when grouping by startOfDay
        entry.dueDate = Calendar.current.startOfDay(for: date)
        entry.status = status
        dismiss()
    }
}
