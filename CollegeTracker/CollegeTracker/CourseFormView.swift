//
//  CourseFormView.swift
//  CollegeTracker
//
//  Create / edit a course. Below the basic fields the 5 fixed grade
//  elements (Final, Midterm, Quiz, Homework, Lab) can be added. Only the
//  elements you add count toward the grade. Each added element has its own
//  weight (%) and one or more dated entries (e.g. two midterms).
//

import SwiftUI
import SwiftData

// MARK: - Draft state (used before / while building elements)

private struct EntryDraft: Identifiable {
    let id = UUID()
    var date: Date = .now
    /// Carried over from an existing entry so scores survive an edit.
    var score: Double? = nil
    var status: StudyStatus = .notStarted
}

private struct ElementDraft: Identifiable {
    let id = UUID()
    var category: GradeCategory
    var weightText: String
    var entries: [EntryDraft]
}

struct CourseFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var semester: Semester?
    var course: Course?

    @State private var code = ""
    @State private var name = ""
    @State private var creditText = ""
    @State private var instructor = ""
    @State private var hasLetter = false
    @State private var letter: LetterGrade = .aa
    @State private var scoringMode: ScoringMode = .weighted
    @State private var drafts: [ElementDraft] = []
    @State private var loaded = false

    private var isEditing: Bool { course != nil }
    private var usesDirectSum: Bool { scoringMode == .directSum }

    private var remainingCategories: [GradeCategory] {
        GradeCategory.allCases
            .filter { cat in !drafts.contains(where: { $0.category == cat }) }
            .sorted { $0.order < $1.order }
    }

    private var totalWeight: Double {
        drafts.reduce(0) { $0 + (Double($1.weightText.replacingOccurrences(of: ",", with: ".")) ?? 0) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Course") {
                    TextField("Code (e.g. CENG214)", text: $code)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                    TextField("Name (e.g. Logic Design)", text: $name)
                        .textInputAutocapitalization(.words)
                    TextField("Credit (e.g. 4)", text: $creditText)
                        .keyboardType(.decimalPad)
                    TextField("Instructor (optional)", text: $instructor)
                        .textInputAutocapitalization(.words)
                }

                Section {
                    Picker("Scoring", selection: $scoringMode.animation()) {
                        ForEach(ScoringMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                } header: {
                    Text("How This Course Is Graded")
                } footer: {
                    Text(scoringMode.explanation)
                }

                ForEach($drafts) { $draft in
                    elementSection($draft)
                }

                if !remainingCategories.isEmpty {
                    Section {
                        ForEach(remainingCategories) { cat in
                            Button { addElement(cat) } label: {
                                Label("Add \(cat.rawValue)", systemImage: "plus.circle.fill")
                                    .foregroundStyle(Theme.grape)
                            }
                        }
                    } header: {
                        Text(drafts.isEmpty ? "Grade Elements" : "Add Another Element")
                    } footer: {
                        if drafts.isEmpty {
                            Text("Add the elements that apply to this course. Only what you add affects the grade. Each element has a weight; add multiple dates for repeated elements (e.g. two midterms).")
                        }
                    }
                }

                if !drafts.isEmpty && !usesDirectSum {
                    Section {
                        HStack {
                            Text("Total weight")
                            Spacer()
                            Text("\(totalWeight.trimmedString)%")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(abs(totalWeight - 100) < 0.01 ? Theme.mint : Theme.tangerine)
                        }
                    } footer: {
                        if abs(totalWeight - 100) >= 0.01 {
                            Text("Element weights add up to \(totalWeight.trimmedString)%. They should total 100%.")
                                .foregroundStyle(Theme.tangerine)
                        }
                    }
                }

                Section {
                    Toggle("Letter grade entered", isOn: $hasLetter.animation())
                    if hasLetter {
                        Picker("Letter grade", selection: $letter) {
                            ForEach(LetterGrade.allCases) { g in
                                Text(g.isPassFail
                                     ? "\(g.rawValue)  (pass/fail)"
                                     : "\(g.rawValue)  (\(g.points.gpaString))")
                                    .tag(g)
                            }
                        }
                    }
                } header: {
                    Text("Final Grade")
                } footer: {
                    Text("Enter the final letter grade yourself once the course is finalized. GPA is calculated from this letter.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper.ignoresSafeArea())
            .navigationTitle(isEditing ? "Edit Course" : "New Course")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(code.trimmingCharacters(in: .whitespaces).isEmpty &&
                                  name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: load)
        }
        .tint(Theme.grape)
    }

    // MARK: Element section

    @ViewBuilder
    private func elementSection(_ draft: Binding<ElementDraft>) -> some View {
        let cat = draft.wrappedValue.category
        Section {
            HStack {
                Label(cat.rawValue, systemImage: cat.systemImage)
                    .font(.headline)
                Spacer()
                if usesDirectSum {
                    Text("scores added up")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    TextField("0", text: draft.weightText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 56)
                    Text("%").foregroundStyle(.secondary)
                }
            }

            ForEach(Array(draft.wrappedValue.entries.enumerated()), id: \.element.id) { index, _ in
                entryRow(draft: draft, index: index, category: cat)
            }

            Button {
                if let idx = drafts.firstIndex(where: { $0.id == draft.wrappedValue.id }) {
                    withAnimation { drafts[idx].entries.append(EntryDraft()) }
                }
            } label: {
                Label("Add new \(cat.rawValue)", systemImage: "plus.circle")
                    .font(.subheadline)
            }

            Button(role: .destructive) {
                removeElement(cat)
            } label: {
                Label("Remove \(cat.rawValue)", systemImage: "trash")
                    .font(.subheadline)
            }
        } header: {
            Text(cat.rawValue)
        }
    }

    @ViewBuilder
    private func entryRow(draft: Binding<ElementDraft>, index: Int, category: GradeCategory) -> some View {
        let entries = draft.entries
        let label = entries.wrappedValue.count > 1 ? "\(category.rawValue) \(index + 1)" : category.rawValue
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.subheadline.weight(.medium))
                DatePicker("", selection: entries[index].date, displayedComponents: .date)
                    .labelsHidden()
                    .font(.caption)
            }
            Spacer()
            if entries.wrappedValue.count > 1 {
                Button(role: .destructive) {
                    if let idx = drafts.firstIndex(where: { $0.id == draft.wrappedValue.id }) {
                        drafts[idx].entries.remove(at: index)
                    }
                } label: {
                    Image(systemName: "minus.circle.fill").foregroundStyle(Theme.danger)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: Mutations

    private func addElement(_ cat: GradeCategory) {
        withAnimation {
            drafts.append(ElementDraft(category: cat,
                                       weightText: cat.suggestedWeight.trimmedString,
                                       entries: [EntryDraft()]))
            drafts.sort { $0.category.order < $1.category.order }
        }
    }

    private func removeElement(_ cat: GradeCategory) {
        withAnimation {
            drafts.removeAll { $0.category == cat }
        }
    }

    // MARK: Load / Save

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let course else { return }
        code = course.code
        name = course.name
        creditText = course.credit.trimmedString
        instructor = course.instructor
        scoringMode = course.scoringMode
        if let lg = course.letterGrade {
            hasLetter = true
            letter = lg
        }
        drafts = course.sortedElements.map { el in
            ElementDraft(
                category: el.category,
                weightText: el.weight.trimmedString,
                entries: el.sortedEntries.map { e in
                    EntryDraft(date: e.dueDate ?? .now,
                               score: e.score,
                               status: e.status)
                }
            )
        }
        if drafts.isEmpty { /* leave empty so add-rows show */ }
    }

    private func save() {
        let credit = Double(creditText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let letterRaw = hasLetter ? letter.rawValue : nil
        let previousLetter = course?.letterGradeRaw

        let target: Course
        if let course {
            course.code = code.trimmingCharacters(in: .whitespaces)
            course.name = name.trimmingCharacters(in: .whitespaces)
            course.credit = credit
            course.instructor = instructor.trimmingCharacters(in: .whitespaces)
            course.letterGradeRaw = letterRaw
            course.scoringMode = scoringMode
            target = course
        } else {
            let new = Course(code: code.trimmingCharacters(in: .whitespaces),
                             name: name.trimmingCharacters(in: .whitespaces),
                             credit: credit,
                             instructor: instructor.trimmingCharacters(in: .whitespaces),
                             letterGradeRaw: letterRaw,
                             scoringMode: scoringMode)
            new.semester = semester
            context.insert(new)
            target = new
        }

        reconcileElements(on: target)
        GradeRevealCenter.shared.gradeSaved(on: target, previous: previousLetter)
        dismiss()
    }

    /// Rebuild the course's elements from the drafts, preserving entry scores
    /// and statuses by position where possible.
    private func reconcileElements(on course: Course) {
        // Remove elements whose category was dropped.
        for el in course.elements where !drafts.contains(where: { $0.category == el.category }) {
            context.delete(el)
        }

        for draft in drafts {
            let weight = Double(draft.weightText.replacingOccurrences(of: ",", with: ".")) ?? 0
            let element: GradeElement
            if let existing = course.elements.first(where: { $0.category == draft.category }) {
                existing.weight = weight
                element = existing
            } else {
                let new = GradeElement(category: draft.category, weight: weight)
                new.course = course
                context.insert(new)
                element = new
            }

            let existingEntries = element.sortedEntries
            for (i, entryDraft) in draft.entries.enumerated() {
                let due = entryDraft.date
                if i < existingEntries.count {
                    let e = existingEntries[i]
                    e.order = i
                    e.dueDate = due
                    // keep its existing score/status
                } else {
                    let e = GradeEntry(order: i,
                                       dueDate: due,
                                       score: entryDraft.score,
                                       status: entryDraft.status)
                    e.element = element
                    context.insert(e)
                }
            }
            // Delete surplus entries beyond the draft count.
            if existingEntries.count > draft.entries.count {
                for e in existingEntries[draft.entries.count...] {
                    context.delete(e)
                }
            }
        }
    }
}
