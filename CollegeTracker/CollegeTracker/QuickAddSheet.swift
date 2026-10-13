//
//  QuickAddSheet.swift
//  CollegeTracker
//
//  "Add a score" — the fastest way to log a grade: pick a course, an
//  element and (when it has several) which entry, then type the score on a
//  big keypad. Sketch: PopAddSheet.dc.html. Opened from Home's "+" and from
//  a course page's "Add" button.
//
//  The score goes onto an existing entry (the first ungraded one by default)
//  or onto a new entry when every existing one is already graded.
//

import SwiftUI
import SwiftData

struct QuickAddSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Semester.order) private var semesters: [Semester]

    /// Course to start on; nil = the first course of the active semester.
    var preselectedCourse: Course? = nil

    @State private var courseID: PersistentIdentifier?
    @State private var elementID: PersistentIdentifier?
    /// nil = "New" (a fresh entry is created on save).
    @State private var entryID: PersistentIdentifier?
    @State private var input = ""
    @State private var didLoad = false

    // MARK: Derived selection

    /// Same "active semester" rule as Home; a preselected course brings its own semester.
    private var courses: [Course] {
        let semester = preselectedCourse?.semester
            ?? semesters.first(where: { $0.isActive == true })
            ?? semesters.last
        return semester?.sortedCourses ?? []
    }

    private var course: Course? { courses.first { $0.persistentModelID == courseID } }

    private var element: GradeElement? {
        guard let course, let elementID else { return nil }
        return course.elements.first { $0.persistentModelID == elementID }
    }

    private var entry: GradeEntry? {
        guard let element, let entryID else { return nil }
        return element.entries.first { $0.persistentModelID == entryID }
    }

    private var usesDirectSum: Bool { course?.usesDirectSum ?? false }
    /// Same ceilings as the inline editor on the course page.
    private var ceiling: Double { usesDirectSum ? 1000 : 100 }
    private var value: Double? { Double(input) }
    private var canSave: Bool { element != nil && value != nil }

    // MARK: Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 12)

            if courses.isEmpty {
                emptyState
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        courseChips
                        elementPicker
                        if element != nil {
                            entryChips
                            scoreDisplay
                            keypad
                        } else if let course, course.elements.isEmpty {
                            note("\(course.displayCode) has no grade elements yet. Add them from the course page with Edit course.")
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Button("Save score", action: save)
                        .buttonStyle(.popPillWide)
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.45)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .padding(.bottom, 12)
                        .background(Theme.white)
                }
            }
        }
        .background(Theme.white.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .onAppear(perform: loadDefaults)
    }

    private var header: some View {
        HStack {
            Text("Add a score")
                .font(PopFont.make(size: 26, weight: .heavy))
                .tracking(26 * -0.01)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.chip))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            note("There are no courses in your active semester yet. Add one from the Semesters tab first.")
            Button("Close") { dismiss() }
                .buttonStyle(.popPill)
        }
        .padding(.horizontal, 20)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(PopTextStyle.body.font)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.lemonTint))
    }

    // MARK: Course chips

    private var courseChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(courses.enumerated()), id: \.element.id) { index, c in
                    let selected = c.persistentModelID == courseID
                    Button { selectCourse(c) } label: {
                        Text(c.displayCode)
                            .font(PopFont.make(size: 14, weight: .heavy))
                            .foregroundStyle(selected ? Theme.onAccent(index) : Theme.muted)
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(Capsule().fill(selected ? Theme.courseAccent(index) : Theme.chip))
                            .overlay(Capsule().strokeBorder(selected ? Theme.ink : .clear,
                                                            lineWidth: Theme.Border.card))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(c.name.isEmpty ? c.displayCode : "\(c.displayCode), \(c.name)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.vertical, 1)
        }
    }

    // MARK: Element picker

    /// The course's own elements, custom ones included. Up to five share the
    /// width like the sketch; more scroll sideways.
    private var elementPicker: some View {
        let elements = course?.sortedElements ?? []
        return Group {
            if elements.count <= 5 {
                HStack(spacing: 8) { elementButtons(elements, fixedWidth: nil) }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { elementButtons(elements, fixedWidth: 64) }
                }
            }
        }
    }

    @ViewBuilder
    private func elementButtons(_ elements: [GradeElement], fixedWidth: CGFloat?) -> some View {
        ForEach(elements) { el in
            let selected = el.persistentModelID == elementID
            let color = Theme.elementColor(el)
            Button { selectElement(el) } label: {
                VStack(spacing: 5) {
                    Image(systemName: el.iconName)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(selected ? Theme.textOn(color) : Theme.muted)
                        .frame(maxWidth: fixedWidth == nil ? .infinity : fixedWidth)
                        .frame(width: fixedWidth, height: 52)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(selected ? color : Theme.chip))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(selected ? Theme.ink : .clear, lineWidth: Theme.Border.card))
                    Text(el.displayName)
                        .font(PopFont.make(size: 11.5, weight: selected ? .heavy : .semibold))
                        .foregroundStyle(selected ? Theme.ink : Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: fixedWidth)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(el.displayName)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }

    // MARK: Entry chips

    /// Which entry the score goes on — "Midterm 1 ✓", "Midterm 2", "New".
    private var entryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if let element {
                    ForEach(element.sortedEntries) { e in
                        entryChip(title: element.label(for: e),
                                  graded: e.isGraded,
                                  selected: e.persistentModelID == entryID) {
                            selectEntry(e)
                        }
                    }
                }
                entryChip(title: "New", graded: false, selected: entryID == nil) {
                    entryID = nil
                    input = ""
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func entryChip(title: String, graded: Bool, selected: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PopChip(title: title, systemImage: graded ? "checkmark" : nil, isSelected: selected)
        }
        .buttonStyle(.plain)
        .accessibilityValue(graded ? "Graded" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Score

    private var scoreDisplay: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(input.isEmpty ? "0" : input)
                .font(PopFont.make(size: 84, weight: .heavy))
                .tracking(84 * -0.04)
                .foregroundStyle(input.isEmpty ? Theme.muted : Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(usesDirectSum ? "pts" : "/ 100")
                .font(PopFont.make(size: 24, weight: .heavy))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Score")
        .accessibilityValue(input.isEmpty ? "empty" : (usesDirectSum ? "\(input) points" : "\(input) out of 100"))
    }

    private var keypad: some View {
        let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(keys, id: \.self) { key in
                Button { press(key) } label: {
                    Group {
                        if key == "⌫" {
                            Image(systemName: "delete.left").font(.system(size: 22, weight: .bold))
                        } else {
                            Text(key).font(PopFont.make(size: 24, weight: .heavy))
                        }
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.chip))
                }
                .buttonStyle(KeyPressStyle())
                .accessibilityLabel(key == "⌫" ? "Delete" : (key == "." ? "Decimal point" : key))
            }
        }
    }

    // MARK: Input

    private func press(_ key: String) {
        if key == "⌫" {
            if !input.isEmpty { input.removeLast() }
            return
        }
        var next = input
        if key == "." {
            guard !next.contains(".") else { return }
            next = next.isEmpty ? "0." : next + "."
        } else {
            // Drop a lone leading zero ("07" → "7").
            next = (next == "0") ? key : next + key
        }
        // At most two decimals, and nothing above the ceiling.
        if let dot = next.firstIndex(of: "."), next[next.index(after: dot)...].count > 2 { return }
        if let v = Double(next), v > ceiling { return }
        input = next
        Haptics.tap()
    }

    // MARK: Selection

    private func loadDefaults() {
        guard !didLoad else { return }
        didLoad = true
        if let preselectedCourse, courses.contains(where: { $0.persistentModelID == preselectedCourse.persistentModelID }) {
            selectCourse(preselectedCourse)
        } else if let first = courses.first {
            selectCourse(first)
        }
    }

    private func selectCourse(_ c: Course) {
        courseID = c.persistentModelID
        // Prefer an element that still has something to grade.
        let pick = c.sortedElements.first { $0.entries.contains { !$0.isGraded } }
            ?? c.sortedElements.first
        if let pick { selectElement(pick) } else { elementID = nil; entryID = nil; input = "" }
    }

    private func selectElement(_ el: GradeElement) {
        elementID = el.persistentModelID
        guard let element else { entryID = nil; input = ""; return }
        if let next = element.sortedEntries.first(where: { !$0.isGraded }) {
            selectEntry(next)
        } else {
            entryID = nil
            input = ""
        }
    }

    private func selectEntry(_ e: GradeEntry) {
        entryID = e.persistentModelID
        input = e.score?.trimmedString ?? ""
    }

    // MARK: Save

    private func save() {
        guard let element, let value else { return }
        let target: GradeEntry
        if let entry {
            target = entry
        } else {
            target = GradeEntry(order: element.entries.count,
                                dueDate: Calendar.current.startOfDay(for: .now))
            context.insert(target)
            target.element = element
        }
        target.score = max(0, min(ceiling, value))
        target.status = .done
        try? context.save()
        Haptics.success()
        dismiss()
    }
}

/// Keypad key: dims and shrinks slightly while pressed.
private struct KeyPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
