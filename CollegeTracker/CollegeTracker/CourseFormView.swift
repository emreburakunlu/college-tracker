//
//  CourseFormView.swift
//  CollegeTracker
//
//  Create / edit a course. Below the basic fields the 5 fixed grade
//  elements (Final, Midterm, Quiz, Homework, Lab) can be added. Only the
//  elements you add count toward the grade. Each added element has its own
//  weight (%) and one or more dated entries (e.g. two midterms).
//
//  It also reviews syllabus imports: given an `importDraft`, it opens
//  pre-filled (merged into the course when updating one) with a note box
//  listing what to check. Nothing is saved until Save.
//

import SwiftUI
import SwiftData

// MARK: - Draft state (used before / while building elements)

private struct EntryDraft: Identifiable {
    let id = UUID()
    /// nil = no date yet (a syllabus that doesn't give one). New rows start on today.
    var date: Date? = .now
    /// Custom name ("Research Take-Home"); nil = automatic ("Homework 2").
    var label: String? = nil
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
    /// A syllabus reading to pre-fill the form with.
    var importDraft: SyllabusImport.CourseDraft? = nil

    @State private var code = ""
    @State private var name = ""
    @State private var creditText = ""
    @State private var instructor = ""
    @State private var hasLetter = false
    @State private var letter: LetterGrade = .aa
    @State private var scoringMode: ScoringMode = .weighted
    @State private var drafts: [ElementDraft] = []
    @State private var loaded = false
    /// Notes about the import shown at the top of the form.
    @State private var importNotes: [String] = []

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
                if let importDraft {
                    importSection(importDraft)
                }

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

    // MARK: Import notes

    private func importSection(_ draft: SyllabusImport.CourseDraft) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Label("Filled in from \(draft.sourceDescription)", systemImage: "doc.text.viewfinder")
                    .font(PopFont.make(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text(draft.readByModel
                     ? "Read on your iPhone with Apple Intelligence. Check everything — it can misread — then tap Save."
                     : "Read with the simple reader. Check everything and fill in what's missing, then tap Save.")
                    .font(PopTextStyle.meta.font)
                    .foregroundStyle(Theme.muted)
            }
            .padding(.vertical, 4)
            ForEach(importNotes, id: \.self) { note in
                Label(note, systemImage: "exclamationmark.circle")
                    .font(PopTextStyle.meta.font)
                    .foregroundStyle(Theme.ink)
            }
        }
        .listRowBackground(Theme.lemonTint)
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
        let auto = entries.wrappedValue.count > 1 ? "\(category.rawValue) \(index + 1)" : category.rawValue
        let label = entries.wrappedValue[index].label ?? auto
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.subheadline.weight(.medium))
                if entries.wrappedValue[index].date != nil {
                    HStack(spacing: 6) {
                        DatePicker("", selection: Binding(
                            get: { entries.wrappedValue[index].date ?? .now },
                            set: { entries.wrappedValue[index].date = $0 }
                        ), displayedComponents: .date)
                            .labelsHidden()
                            .font(.caption)
                        Button {
                            entries.wrappedValue[index].date = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove date")
                    }
                } else {
                    Button {
                        entries.wrappedValue[index].date = Calendar.current.startOfDay(for: .now)
                    } label: {
                        Label("Add date", systemImage: "calendar.badge.plus").font(.caption)
                    }
                    .buttonStyle(.borderless)
                }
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
        defer { if let importDraft { applyImport(importDraft) } }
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
                    EntryDraft(date: e.dueDate,
                               label: e.customLabel,
                               score: e.score,
                               status: e.status)
                }
            )
        }
        if drafts.isEmpty { /* leave empty so add-rows show */ }
    }

    /// Merges a syllabus reading into the form: fields it found replace
    /// what's there, its elements are added or updated (keeping any scores
    /// already entered), and elements it doesn't mention are left alone.
    private func applyImport(_ d: SyllabusImport.CourseDraft) {
        if !d.code.isEmpty { code = d.code }
        if !d.name.isEmpty { name = d.name }
        if !d.instructor.isEmpty { instructor = d.instructor }
        if let credits = d.credits { creditText = credits.trimmedString }
        if !d.elements.isEmpty { scoringMode = .weighted }

        for el in d.elements {
            let imported = el.entries.map { EntryDraft(date: $0.date, label: $0.label) }
            if let idx = drafts.firstIndex(where: { $0.category == el.category }) {
                drafts[idx].weightText = el.weight.trimmedString
                for (i, entry) in imported.enumerated() {
                    if i < drafts[idx].entries.count {
                        // Keep the score; take the syllabus's date and name when it has them.
                        if let date = entry.date { drafts[idx].entries[i].date = date }
                        if let label = entry.label { drafts[idx].entries[i].label = label }
                    } else {
                        drafts[idx].entries.append(entry)
                    }
                }
            } else {
                drafts.append(ElementDraft(category: el.category,
                                           weightText: el.weight.trimmedString,
                                           entries: imported))
            }
        }
        drafts.sort { $0.category.order < $1.category.order }

        var notes = d.notes
        let untouched = drafts.filter { dr in !d.elements.contains { $0.category == dr.category } }
        if !untouched.isEmpty {
            let names = untouched.map(\.category.rawValue).joined(separator: ", ")
            notes.append("\(names) isn't in the syllabus and was left as it was — remove it if it no longer applies.")
        }
        importNotes = notes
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
                let due = entryDraft.date.map { Calendar.current.startOfDay(for: $0) }
                if i < existingEntries.count {
                    let e = existingEntries[i]
                    e.order = i
                    e.dueDate = due
                    e.customLabel = entryDraft.label
                    // keep its existing score/status
                } else {
                    let e = GradeEntry(order: i,
                                       dueDate: due,
                                       score: entryDraft.score,
                                       status: entryDraft.status,
                                       customLabel: entryDraft.label)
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
