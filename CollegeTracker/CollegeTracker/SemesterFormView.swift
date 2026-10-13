//
//  SemesterFormView.swift
//  CollegeTracker
//

import SwiftUI
import SwiftData

struct SemesterFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// Existing semester to edit, or nil to create a new one.
    var semester: Semester?
    var nextOrder: Int = 1

    @State private var name: String = ""

    private var isEditing: Bool { semester != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Semester") {
                    TextField("Name (e.g. Semester 5, Fall 2026)", text: $name)
                        .textInputAutocapitalization(.words)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(isEditing ? "Edit Semester" : "New Semester")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { if let semester { name = semester.name } }
        }
        .tint(Theme.grape)
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let semester {
            semester.name = trimmed
        } else {
            let new = Semester(name: trimmed, order: nextOrder)
            context.insert(new)
        }
        dismiss()
    }
}
