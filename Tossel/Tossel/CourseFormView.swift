//
//  CourseFormView.swift
//  Tossel
//
//  Create / edit a course. Below the basic fields come its grade elements:
//  any of the five standard types (Final, Midterm, Quiz, Homework, Lab) and
//  any number of custom ones ("Term Project"). Each element has a weight
//  (%), one or more dated entries, and optional rules — count only the best
//  N entries, give each entry its own %, a minimum to pass, or bonus credit.
//
//  It also reviews syllabus imports and assistant drafts: given an
//  `importDraft`, it opens pre-filled (merged into the course when updating
//  one) with a note box listing what to check. Nothing is saved until Save.
//

import SwiftUI
import SwiftData

// MARK: - Draft state

private struct EntryDraft: Identifiable {
    let id = UUID()
    /// The stored entry this row edits; nil for a new row.
    var entryID: PersistentIdentifier? = nil
    /// nil = no date yet (a syllabus that doesn't give one). New rows start on today.
    var date: Date? = Calendar.current.startOfDay(for: .now)
    /// Custom name ("Research Take-Home"); nil = automatic ("Homework 2").
    var label: String? = nil
    /// This entry's own % when the element is itemized.
    var weightText: String = ""
    /// Carried over from an existing entry so scores survive an edit.
    var score: Double? = nil
    var status: StudyStatus = .notStarted
}

private struct ElementDraft: Identifiable {
    let id = UUID()
    /// The stored element this section edits; nil for a new element.
    var elementID: PersistentIdentifier? = nil
    var category: GradeCategory
    var customName: String = ""
    var customIcon: String? = nil
    var weightText: String
    var entries: [EntryDraft]
    // Rules
    var dropLowest: Int = 0
    var itemized: Bool = false
    var minimumText: String = ""
    var isBonus: Bool = false
    var showsRules: Bool = false

    var name: String {
        category == .custom
            ? (customName.trimmingCharacters(in: .whitespaces).isEmpty ? "Custom element" : customName)
            : category.rawValue
    }

    var hasRules: Bool { dropLowest > 0 || itemized || !minimumText.isEmpty || isBonus }

    /// Itemized elements are worth the sum of their entries.
    var effectiveWeight: Double {
        if itemized { return entries.reduce(0) { $0 + number($1.weightText) } }
        return number(weightText)
    }
}

private func number(_ text: String) -> Double {
    Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0
}

/// Icons offered for custom elements.
private let customIcons = ["star", "hammer", "person.wave.2", "doc.richtext", "checklist",
                           "bubble.left.and.text.bubble.right", "chart.bar", "paintbrush", "music.note", "figure.run"]

struct CourseFormView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    var semester: Semester?
    var course: Course?
    /// A syllabus or assistant reading to pre-fill the form with.
    var importDraft: SyllabusImport.CourseDraft? = nil

    @State private var code = ""
    @State private var name = ""
    @State private var creditText = ""
    @State private var instructor = ""
    @State private var hasLetter = false
    @State private var letter = LetterGrade.allCases.first?.rawValue ?? ""
    @State private var scoringMode: ScoringMode = .weighted
    @State private var drafts: [ElementDraft] = []
    @State private var loaded = false
    /// Notes about the import shown at the top of the form.
    @State private var importNotes: [String] = []
    /// The entry whose date was just added: its calendar opens right away.
    @State private var justAddedDate: UUID?

    private var isEditing: Bool { course != nil }
    private var usesDirectSum: Bool { scoringMode == .directSum }

    private var remainingStandard: [GradeCategory] {
        GradeCategory.standard.filter { cat in !drafts.contains(where: { $0.category == cat }) }
    }

    /// Bonus elements sit outside the 100%.
    private var totalWeight: Double {
        drafts.filter { !$0.isBonus }.reduce(0) { $0 + $1.effectiveWeight }
    }

    var body: some View {
        PopSheet(title: isEditing ? "Edit course" : "New course",
                 canSave: !(code.trimmingCharacters(in: .whitespaces).isEmpty &&
                            name.trimmingCharacters(in: .whitespaces).isEmpty),
                 onSave: save) {
            if let importDraft {
                importSection(importDraft)
            }

            PopFormSection("Course") {
                courseField("Code (e.g. MATH101)", text: $code, capitalization: .characters)
                courseField("Name (e.g. Logic Design)", text: $name, capitalization: .words)
                courseField("Credit (e.g. 4)", text: $creditText, keyboard: .decimalPad)
                courseField("Instructor (optional)", text: $instructor, capitalization: .words)
            }

            PopFormSection("How this course is graded", footer: scoringMode.explanation) {
                PopChipPicker(options: ScoringMode.allCases,
                              selection: $scoringMode.animation(),
                              title: { $0.rawValue })
            }

            ForEach($drafts) { $draft in
                elementSection($draft)
            }

            PopFormSection(drafts.isEmpty ? "Grade elements" : "Add another element",
                           footer: drafts.isEmpty
                           ? "Add the elements that apply to this course. Only what you add affects the grade. Use a custom element for anything else — a project, a presentation, attendance."
                           : nil) {
                ForEach(remainingStandard) { cat in
                    PopAddRow(title: "Add \(cat.rawValue)") { addElement(cat) }
                }
                PopAddRow(title: "Add custom element", systemImage: "sparkles") { addElement(.custom) }
            }

            if !drafts.isEmpty && !usesDirectSum {
                let balanced = abs(totalWeight - 100) < 0.01
                PopFormSection(footer: balanced ? nil
                               : "Element weights add up to \(totalWeight.trimmedString)%. They should total 100% (bonus elements don't count).",
                               footerColor: Theme.tangerine) {
                    PopFormRow(title: "Total weight") {
                        Text("\(totalWeight.trimmedString)%")
                            .font(PopFont.make(size: 18, weight: .heavy).monospacedDigit())
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 34)
                            .background(Capsule().fill(balanced ? Theme.mint : Theme.lemon))
                            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
                    }
                }
            }

            PopFormSection("Final grade",
                           footer: "Enter the final letter grade yourself once the course is finalized. GPA is calculated from this letter.") {
                Toggle("Letter grade entered", isOn: $hasLetter.animation())
                    .toggleStyle(.pop)
                    .font(PopFont.make(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                if hasLetter {
                    PopRowDivider()
                    PopFormRow(title: "Letter grade") {
                        Menu {
                            Picker("Letter grade", selection: $letter) {
                                ForEach(LetterGrade.allCases) { g in
                                    Text(g.isPassFail
                                         ? "\(g.rawValue)  (no GPA)"
                                         : "\(g.rawValue)  (\(g.points.gpaString))")
                                        .tag(g.rawValue)
                                }
                                if LetterGrade(rawValue: letter) == nil, !letter.isEmpty {
                                    Text("\(letter)  (not on your scale)").tag(letter)
                                }
                            }
                        } label: {
                            PopOutlinePill(title: letter, systemImage: "chevron.up.chevron.down")
                        }
                    }
                }
            }
        }
        .onAppear(perform: load)
    }

    private func courseField(_ placeholder: String, text: Binding<String>,
                             capitalization: TextInputAutocapitalization = .never,
                             keyboard: UIKeyboardType = .default) -> some View {
        TextField(placeholder, text: text)
            .autocorrectionDisabled()
            .textInputAutocapitalization(capitalization)
            .keyboardType(keyboard)
            .popFieldText()
            .popFieldBox()
    }

    // MARK: Import notes

    private func importSection(_ draft: SyllabusImport.CourseDraft) -> some View {
        PopFormSection(fill: Theme.lemonTint) {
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
            ForEach(importNotes, id: \.self) { note in
                Label(note, systemImage: "exclamationmark.circle")
                    .font(PopTextStyle.meta.font)
                    .foregroundStyle(Theme.ink)
            }
        }
    }

    // MARK: Element section

    @ViewBuilder
    private func elementSection(_ draft: Binding<ElementDraft>) -> some View {
        let d = draft.wrappedValue
        PopFormSection {
            HStack(spacing: 10) {
                if d.category == .custom {
                    Menu {
                        ForEach(customIcons, id: \.self) { icon in
                            Button { draft.wrappedValue.customIcon = icon } label: { Image(systemName: icon) }
                        }
                    } label: {
                        Image(systemName: d.customIcon ?? GradeCategory.custom.systemImage)
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(Theme.chip))
                    }
                    .accessibilityLabel("Choose icon")
                    TextField("Name (e.g. Term Project)", text: draft.customName)
                        .textInputAutocapitalization(.words)
                        .popFieldText()
                } else {
                    Label(d.category.rawValue, systemImage: d.category.systemImage)
                        .font(PopFont.make(size: 18, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                }
                Spacer()
                if usesDirectSum {
                    Text("scores added up").font(PopTextStyle.caption.font).foregroundStyle(Theme.muted)
                } else if d.itemized {
                    Text("\(d.effectiveWeight.trimmedString)%")
                        .font(PopFont.make(size: 17, weight: .heavy).monospacedDigit())
                        .foregroundStyle(Theme.muted)
                        .accessibilityLabel("Weight \(d.effectiveWeight.trimmedString) percent, from the items")
                } else {
                    weightField(draft.weightText, width: 50)
                    Text("%").font(PopFont.make(size: 17, weight: .heavy)).foregroundStyle(Theme.muted)
                }
            }

            ForEach(Array(d.entries.enumerated()), id: \.element.id) { index, _ in
                PopRowDivider()
                entryRow(draft: draft, index: index)
            }

            PopRowDivider()
            PopAddRow(title: "Add new \(d.name)", systemImage: "plus.circle") {
                withAnimation { draft.wrappedValue.entries.append(EntryDraft()) }
            }

            PopRowDivider()
            Button {
                withAnimation { draft.showsRules.wrappedValue.toggle() }
            } label: {
                HStack {
                    Label(d.hasRules ? "Rules · \(ruleSummary(d))" : "Rules",
                          systemImage: "slider.horizontal.3")
                        .font(PopFont.make(size: 15, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.muted)
                        .rotationEffect(.degrees(d.showsRules ? 180 : 0))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if d.showsRules {
                rules(draft)
            }

            PopRowDivider()
            PopAddRow(title: "Remove \(d.name)", systemImage: "trash", color: Theme.danger) {
                withAnimation { drafts.removeAll { $0.id == d.id } }
            }
        }
    }

    private func weightField(_ text: Binding<String>, width: CGFloat) -> some View {
        TextField("0", text: text)
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .popFieldText()
            .padding(.horizontal, 8)
            .frame(width: width + 16, height: 40)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.chip))
    }

    private func stepperButton(_ systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Theme.chip))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
    }

    @ViewBuilder
    private func rules(_ draft: Binding<ElementDraft>) -> some View {
        let d = draft.wrappedValue
        if d.entries.count > 1 && !d.itemized {
            PopFormRow(title: d.dropLowest == 0
                       ? "All \(d.entries.count) count"
                       : "Best \(d.entries.count - d.dropLowest) of \(d.entries.count) count",
                       subtitle: "Drop the lowest scores") {
                HStack(spacing: 0) {
                    stepperButton("minus", enabled: d.dropLowest > 0) { draft.dropLowest.wrappedValue -= 1 }
                    stepperButton("plus", enabled: d.dropLowest < d.entries.count - 1) { draft.dropLowest.wrappedValue += 1 }
                }
            }
        }
        if !usesDirectSum && d.entries.count > 1 {
            Toggle(isOn: Binding(
                get: { d.itemized },
                set: { on in
                    withAnimation {
                        draft.wrappedValue.itemized = on
                        if on {
                            // Start from an even split of the current weight.
                            let share = number(d.weightText) / Double(max(d.entries.count, 1))
                            for i in draft.wrappedValue.entries.indices where draft.wrappedValue.entries[i].weightText.isEmpty {
                                draft.wrappedValue.entries[i].weightText = share.trimmedString
                            }
                            draft.wrappedValue.dropLowest = 0
                        } else {
                            draft.wrappedValue.weightText = d.effectiveWeight.trimmedString
                        }
                    }
                })) {
                ruleLabel("Different % for each item", "e.g. HW1 5%, HW2 15%")
            }
            .toggleStyle(.pop)
        }
        PopFormRow(title: "Minimum to pass",
                   subtitle: usesDirectSum ? "Points needed in this element" : "Score needed in this element, out of 100") {
            TextField("none", text: draft.minimumText)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .popFieldText()
                .padding(.horizontal, 8)
                .frame(width: 80, height: 40)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.chip))
        }
        if !usesDirectSum {
            Toggle(isOn: draft.isBonus) {
                ruleLabel("Bonus (extra credit)", "Added on top; not part of the 100%")
            }
            .toggleStyle(.pop)
        }
    }

    private func ruleLabel(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(PopFont.make(size: 16, weight: .heavy)).foregroundStyle(Theme.ink)
            Text(subtitle).font(PopTextStyle.caption.font).foregroundStyle(Theme.muted)
        }
    }

    private func ruleSummary(_ d: ElementDraft) -> String {
        var parts: [String] = []
        if d.dropLowest > 0 { parts.append("best \(d.entries.count - d.dropLowest) of \(d.entries.count)") }
        if d.itemized { parts.append("own % per item") }
        if !d.minimumText.isEmpty { parts.append("min \(d.minimumText)") }
        if d.isBonus { parts.append("bonus") }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder
    private func entryRow(draft: Binding<ElementDraft>, index: Int) -> some View {
        let d = draft.wrappedValue
        let entries = draft.entries
        let auto = d.entries.count > 1 ? "\(d.name) \(index + 1)" : d.name
        let label = d.entries[index].label ?? auto
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                // Rename this one entry ("Step 1" next to "Project 3"); empty goes back to the automatic name.
                TextField(auto, text: Binding(
                    get: { entries.wrappedValue[index].label ?? "" },
                    set: { entries.wrappedValue[index].label = $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
                ))
                .font(PopFont.make(size: 16, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .tint(Theme.grape)
                .submitLabel(.done)
                .accessibilityLabel("Name of \(auto)")
                if d.entries[index].date != nil {
                    HStack(spacing: 4) {
                        PopDateChip(date: Binding(
                            get: { entries.wrappedValue[index].date ?? .now },
                            set: { entries.wrappedValue[index].date = $0 }
                        ), small: true, openOnAppear: justAddedDate == entries.wrappedValue[index].id)
                        Button {
                            entries.wrappedValue[index].date = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Theme.muted)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove date")
                    }
                } else {
                    Button {
                        entries.wrappedValue[index].date = Calendar.current.startOfDay(for: .now)
                        justAddedDate = entries.wrappedValue[index].id
                    } label: {
                        Label("Add date", systemImage: "calendar.badge.plus")
                            .font(PopFont.make(size: 13, weight: .heavy))
                            .foregroundStyle(Theme.grape)
                            .frame(minHeight: 36)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
            if d.itemized && !usesDirectSum {
                weightField(entries[index].weightText, width: 40)
                    .accessibilityLabel("\(label) weight")
                Text("%").font(PopFont.make(size: 17, weight: .heavy)).foregroundStyle(Theme.muted)
            }
            if d.entries.count > 1 {
                Button {
                    withAnimation {
                        draft.wrappedValue.entries.remove(at: index)
                        draft.wrappedValue.dropLowest = min(draft.wrappedValue.dropLowest,
                                                            max(draft.wrappedValue.entries.count - 1, 0))
                    }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(Theme.danger)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(label)")
            }
        }
    }

    // MARK: Mutations

    private func addElement(_ cat: GradeCategory) {
        withAnimation {
            drafts.append(ElementDraft(category: cat,
                                       weightText: cat.suggestedWeight.trimmedString,
                                       entries: [EntryDraft()]))
            sortDrafts()
        }
    }

    private func sortDrafts() {
        // Stable: custom elements keep the order they were added in.
        drafts = drafts.enumerated().sorted {
            $0.element.category.order != $1.element.category.order
                ? $0.element.category.order < $1.element.category.order
                : $0.offset < $1.offset
        }.map(\.element)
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
        if let raw = course.letterGradeRaw {
            hasLetter = true
            letter = raw
        }
        drafts = course.sortedElements.map { el in
            ElementDraft(
                elementID: el.persistentModelID,
                category: el.category,
                customName: el.customName ?? "",
                customIcon: el.customIcon,
                weightText: el.weight.trimmedString,
                entries: el.sortedEntries.map { e in
                    EntryDraft(entryID: e.persistentModelID,
                               date: e.dueDate,
                               label: e.customLabel,
                               weightText: e.weight.map(\.trimmedString) ?? "",
                               score: e.score,
                               status: e.status)
                },
                dropLowest: el.dropLowest ?? 0,
                itemized: el.isItemized,
                minimumText: el.minimumScore.map(\.trimmedString) ?? "",
                isBonus: el.bonus
            )
        }
    }

    /// Merges a reading into the form: fields it found replace what's there,
    /// its elements are added or updated (keeping any scores already
    /// entered), and elements it doesn't mention are left alone.
    private func applyImport(_ d: SyllabusImport.CourseDraft) {
        if !d.code.isEmpty { code = d.code }
        if !d.name.isEmpty { name = d.name }
        if !d.instructor.isEmpty { instructor = d.instructor }
        if let credits = d.credits { creditText = credits.trimmedString }
        if !d.elements.isEmpty && course == nil { scoringMode = .weighted }

        var touched = Set<UUID>()
        for el in d.elements {
            let imported = el.entries.map {
                EntryDraft(date: $0.date, label: $0.label, weightText: $0.weight.map(\.trimmedString) ?? "")
            }
            let match = drafts.firstIndex { dr in
                el.category == .custom
                    ? dr.category == .custom && SyllabusImport.fold(dr.customName) == SyllabusImport.fold(el.customName ?? "")
                    : dr.category == el.category
            }
            if let idx = match {
                if el.weight > 0 { drafts[idx].weightText = el.weight.trimmedString }
                for (i, entry) in imported.enumerated() {
                    if i < drafts[idx].entries.count {
                        // Keep the score; take the reading's date, name and % when it has them.
                        if let date = entry.date { drafts[idx].entries[i].date = date }
                        if let label = entry.label { drafts[idx].entries[i].label = label }
                        if !entry.weightText.isEmpty { drafts[idx].entries[i].weightText = entry.weightText }
                    } else {
                        drafts[idx].entries.append(entry)
                    }
                }
                applyRules(el, to: &drafts[idx])
                touched.insert(drafts[idx].id)
            } else {
                var new = ElementDraft(category: el.category,
                                       customName: el.customName ?? "",
                                       customIcon: el.customIcon,
                                       weightText: el.weight.trimmedString,
                                       entries: imported.isEmpty ? [EntryDraft(date: nil)] : imported)
                applyRules(el, to: &new)
                touched.insert(new.id)
                drafts.append(new)
            }
        }
        sortDrafts()

        var notes = d.notes
        if !d.elements.isEmpty, d.replacesGrading {
            let untouched = drafts.filter { !touched.contains($0.id) }
            if !untouched.isEmpty {
                let names = untouched.map(\.name).joined(separator: ", ")
                notes.append("\(names) isn't in the syllabus and was left as it was — remove it if it no longer applies.")
            }
        }
        importNotes = notes
    }

    private func applyRules(_ el: SyllabusImport.ElementDraft, to draft: inout ElementDraft) {
        if el.entries.contains(where: { ($0.weight ?? 0) > 0 }) { draft.itemized = true }
        if let drop = el.dropLowest, !draft.itemized {
            draft.dropLowest = max(0, min(drop, max(draft.entries.count - 1, 0)))
        }
        if let minimum = el.minimumScore { draft.minimumText = minimum > 0 ? minimum.trimmedString : "" }
        if let bonus = el.isBonus { draft.isBonus = bonus }
        draft.showsRules = draft.hasRules
    }

    private func save() {
        let credit = number(creditText)
        let letterRaw = hasLetter && !letter.isEmpty ? letter : nil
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

    /// Rebuild the course's elements from the drafts, preserving each entry's
    /// score and status.
    private func reconcileElements(on course: Course) {
        let kept = Set(drafts.compactMap(\.elementID))
        for el in course.elements where !kept.contains(el.persistentModelID) {
            context.delete(el)
        }

        for draft in drafts {
            let element: GradeElement
            if let id = draft.elementID, let existing = course.elements.first(where: { $0.persistentModelID == id }) {
                element = existing
            } else {
                element = GradeElement(category: draft.category, weight: 0)
                element.course = course
                context.insert(element)
            }
            element.weight = draft.effectiveWeight
            if draft.category == .custom {
                let trimmed = draft.customName.trimmingCharacters(in: .whitespaces)
                element.customName = trimmed.isEmpty ? "Custom" : trimmed
                element.customIcon = draft.customIcon
            }
            element.dropLowest = draft.dropLowest > 0 && !draft.itemized ? draft.dropLowest : nil
            let minimum = number(draft.minimumText)
            element.minimumScore = minimum > 0 ? minimum : nil
            element.isBonus = draft.isBonus ? true : nil

            let keptEntries = Set(draft.entries.compactMap(\.entryID))
            for e in element.entries where !keptEntries.contains(e.persistentModelID) {
                context.delete(e)
            }
            for (i, entryDraft) in draft.entries.enumerated() {
                let entry: GradeEntry
                if let id = entryDraft.entryID, let existing = element.entries.first(where: { $0.persistentModelID == id }) {
                    entry = existing   // keeps its score and status
                } else {
                    entry = GradeEntry(order: i, score: entryDraft.score, status: entryDraft.status)
                    entry.element = element
                    context.insert(entry)
                }
                entry.order = i
                entry.dueDate = entryDraft.date.map { Calendar.current.startOfDay(for: $0) }
                entry.customLabel = entryDraft.label
                let w = number(entryDraft.weightText)
                entry.weight = draft.itemized && w > 0 ? w : nil
            }
        }
    }
}
