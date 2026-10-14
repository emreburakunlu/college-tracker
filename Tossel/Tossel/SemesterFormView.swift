//
//  SemesterFormView.swift
//  Tossel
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
        PopSheet(title: isEditing ? "Edit semester" : "New semester",
                 canSave: !name.trimmingCharacters(in: .whitespaces).isEmpty,
                 onSave: save) {
            PopFormSection("Semester") {
                TextField("Name (e.g. Semester 5, Fall 2026)", text: $name)
                    .textInputAutocapitalization(.words)
                    .popFieldText()
                    .popFieldBox()
            }
        }
        .onAppear { if let semester { name = semester.name } }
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
