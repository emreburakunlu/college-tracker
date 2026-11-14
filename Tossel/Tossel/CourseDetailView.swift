//
//  CourseDetailView.swift
//  Tossel
//
//  Course page — tilted header card, "Average so far" / "If final = 0",
//  the final calculator, and one row per grade element that expands into
//  its inline-editable entries. Sketch: PopCourse.dc.html.
//

import SwiftUI
import SwiftData

struct CourseDetailView: View {
    @Bindable var course: Course

    @State private var showingEditCourse = false
    @State private var showingQuickAdd = false
    @State private var showingImport = false
    /// Elements whose entries are showing.
    @State private var expanded: Set<PersistentIdentifier> = []

    private var accentIndex: Int { Theme.accentIndex(of: course) }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                    .padding(.vertical, 4)
                statCards
                if !course.usesDirectSum && !course.elements.isEmpty && !course.weightsAreComplete {
                    weightWarning
                }
                if let standing = FinalCalculator.standing(for: course) {
                    FinalCalculatorCard(standing: standing, course: course)
                }
                elementsSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            // Room to scroll the last row out from under "Add".
            .padding(.bottom, course.elements.isEmpty ? 24 : 84)
        }
        .scrollDismissesKeyboard(.interactively)

            if !course.elements.isEmpty {
                Button { showingQuickAdd = true } label: {
                    Label("Add", systemImage: "plus")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.popPill)
                .accessibilityLabel("Add a score")
                .padding(.trailing, 22)
                .padding(.bottom, 8)
                .ignoresSafeArea(.keyboard, edges: .bottom)
            }
        }
        .background(Theme.paper.ignoresSafeArea())
        // The system bar stays (with its back button) rather than a custom
        // one: hiding it turns off the edge swipe-back gesture.
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if course.semester != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingImport = true } label: {
                        Image(systemName: "doc.text.viewfinder")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.ink)
                    }
                    .accessibilityLabel("Update from syllabus")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit course") { showingEditCourse = true }
                    .font(PopFont.make(size: 14, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            }
        }
        .popTabBarHidden()
        .popKeyboardDone()
        .sheet(isPresented: $showingEditCourse) { CourseFormView(course: course) }
        .sheet(isPresented: $showingQuickAdd) { QuickAddSheet(preselectedCourse: course) }
        .sheet(isPresented: $showingImport) {
            if let semester = course.semester { SyllabusImportView(semester: semester, course: course) }
        }
    }

    // MARK: - Header card

    private var header: some View {
        let text = Theme.onAccent(accentIndex)
        return PopHeroCard(fill: Theme.courseAccent(accentIndex), tilt: Theme.Tilt.courseHeader) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(overline)
                        .font(PopFont.make(size: 13, weight: .heavy))
                        .tracking(13 * 0.08)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(course.name.isEmpty ? course.displayCode : course.name)
                        .font(PopFont.make(size: 28, weight: .heavy))
                        .tracking(28 * -0.02)
                        .fixedSize(horizontal: false, vertical: true)
                    if !course.instructor.isEmpty {
                        Text(course.instructor)
                            .font(PopFont.make(size: 13.5, weight: .semibold))
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(text)
                .frame(maxWidth: .infinity, alignment: .leading)

                // Ungraded: white so the dash stands out on the coloured card.
                // Tap to record the grade the teacher actually gave, which can
                // differ from the calculated average.
                Menu {
                    Picker("Letter grade", selection: letterBinding) {
                        Text("No grade yet").tag(String?.none)
                        ForEach(LetterGrade.allCases) { g in
                            Text(g.rawValue).tag(Optional(g.rawValue))
                        }
                        // Keep a letter from before the scale changed selectable.
                        if let raw = course.letterGradeRaw, LetterGrade(rawValue: raw) == nil {
                            Text("\(raw) (not on your scale)").tag(Optional(raw))
                        }
                    }
                } label: {
                    PopGradeBadge(grade: course.letterGrade,
                                  fillOverride: course.letterGrade == nil ? Theme.white : nil,
                                  size: 68, bordered: true)
                }
                .accessibilityLabel("Final letter grade: \(course.letterGrade?.rawValue ?? "none")")
                .accessibilityHint("Opens a menu to change the letter grade")
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var letterBinding: Binding<String?> {
        Binding(get: { course.letterGradeRaw },
                set: { raw in
                    let previous = course.letterGradeRaw
                    course.letterGradeRaw = raw
                    GradeRevealCenter.shared.gradeSaved(on: course, previous: previous)
                })
    }

    /// "PSYC101 · 3 CREDITS"
    private var overline: String {
        let credits = course.credit > 0
            ? "\(course.credit.trimmedString) CREDIT\(course.credit == 1 ? "" : "S")" : nil
        return [course.code.isEmpty ? nil : course.code.uppercased(), credits]
            .compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Stat cards

    private var statCards: some View {
        HStack(spacing: 10) {
            if course.usesDirectSum {
                statCard(title: "Points so far",
                         value: course.directTotal?.trimmedString ?? "—")
                statCard(title: "Graded",
                         value: "\(course.gradedEntryCount)/\(course.entryCount)")
            } else {
                statCard(title: "Average so far",
                         value: course.currentAverage.map { "\($0.trimmedString)%" } ?? "—")
                statCard(title: "If final = 0",
                         value: course.projectedGrade?.trimmedString ?? "—")
            }
        }
    }

    private func statCard(title: String, value: String) -> some View {
        // A dash at this size reads as a bar, so say it in words.
        let empty = value == "—"
        return PopCard {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).popText(.caption)
                Text(empty ? "No scores yet" : value)
                    .font(PopFont.make(size: empty ? 18 : 32, weight: .heavy))
                    .frame(minHeight: 38, alignment: .leading)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
        }
        .accessibilityElement(children: .combine)
    }

    private var weightWarning: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 15, weight: .bold))
            Text("Weights add up to \(course.totalWeight.trimmedString)%, not 100%. Edit the course to fix them.")
                .font(PopTextStyle.meta.font)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.ink)
        .padding(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.lemonTint))
    }

    // MARK: - Elements

    @ViewBuilder
    private var elementsSection: some View {
        if course.elements.isEmpty {
            PopCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("No grade elements yet").popText(.cardTitle)
                    Text("Add the Final, Midterms, Quizzes and the rest this course is graded on.")
                        .popText(.caption)
                    Button("Add elements") { showingEditCourse = true }
                        .buttonStyle(.popPill)
                        .padding(.top, 4)
                }
                .padding(16)
            }
        } else {
            VStack(spacing: 8) {
                ForEach(course.elementsByDate) { element in
                    ElementRow(element: element,
                               usesDirectSum: course.usesDirectSum,
                               isExpanded: expansionBinding(for: element))
                }
            }
        }
    }

    private func expansionBinding(for element: GradeElement) -> Binding<Bool> {
        Binding(
            get: { expanded.contains(element.persistentModelID) },
            set: { open in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    if open { expanded.insert(element.persistentModelID) }
                    else { expanded.remove(element.persistentModelID) }
                }
            }
        )
    }
}

// MARK: - Final calculator

private struct FinalCalculatorCard: View {
    let standing: FinalCalculator.Standing
    let course: Course
    @State private var target: Double

    init(standing: FinalCalculator.Standing, course: Course) {
        self.standing = standing
        self.course = course
        _target = State(initialValue: course.targetAverage ?? 70)
    }

    private static let step: Double = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).popText(.cardTitle)

            HStack(spacing: 10) {
                Text("I want an average of")
                    .font(PopFont.make(size: 13.5, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                stepper
            }

            HStack(alignment: .firstTextBaseline) {
                Text(resultLabel)
                    .font(PopFont.make(size: 13.5, weight: .semibold))
                Spacer()
                Text(resultValue)
                    .font(PopFont.make(size: 26, weight: .heavy))
                    .foregroundStyle(Theme.lemon)
            }
            .foregroundStyle(Theme.white)
            .padding(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14))
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.ink))
            .accessibilityElement(children: .combine)

            ForEach(minimumNotes, id: \.self) { note in
                Label(note, systemImage: "exclamationmark.triangle.fill")
                    .font(PopFont.make(size: 12.5, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            }

            Text(remainingCaption)
                .font(PopFont.make(size: 12, weight: .semibold))
                .foregroundStyle(Theme.ink)
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.lemon))
        .onChange(of: target) { _, new in course.targetAverage = new }
    }

    /// The sketch's question when only the final is left; otherwise it asks
    /// about everything still ungraded.
    private var title: String {
        let onlyFinal = standing.remaining.count == 1 && standing.remaining[0].category == .final
        return onlyFinal ? "What do I need on the final?" : "What do I need on the rest?"
    }

    /// "Final also needs at least 40 to pass." when that's more than the average needed.
    private var minimumNotes: [String] {
        let needed: Double
        switch outcome {
        case .needs(let v), .outOfReach(let v): needed = v
        case .alreadyThere: needed = 0
        }
        return standing.minimumsAbove(needed).map {
            "\($0.element.displayName) also needs at least \($0.minimum.trimmedString) to pass."
        }
    }

    private var remainingCaption: String {
        let names = standing.remaining.map(\.displayName).joined(separator: ", ")
        return "Still to grade: \(names) · \(standing.remainingWeight.trimmedString)% of the course"
    }

    private var outcome: FinalCalculator.Outcome {
        FinalCalculator.outcome(target: target, standing: standing)
    }

    private var resultLabel: String {
        switch outcome {
        case .needs:        return "Score needed"
        case .alreadyThere: return "Already secured"
        case .outOfReach:   return "Out of reach — needs"
        }
    }

    private var resultValue: String {
        switch outcome {
        case .needs(let v):      return String(format: "%.1f", v)
        case .alreadyThere:      return "✓"
        case .outOfReach(let v): return String(format: "%.1f", v)
        }
    }

    private var stepper: some View {
        HStack(spacing: 4) {
            stepButton(symbol: "minus", label: "Lower target") {
                target = max(0, target - Self.step)
            }
            Text("\(Int(target))%")
                .font(PopFont.make(size: 17, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .monospacedDigit()
                .frame(minWidth: 48)
            stepButton(symbol: "plus", label: "Raise target") {
                target = min(100, target + Self.step)
            }
        }
        .padding(.horizontal, 2)
        .background(Capsule().fill(Theme.white))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Target average")
        .accessibilityValue("\(Int(target)) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: target = min(100, target + Self.step)
            case .decrement: target = max(0, target - Self.step)
            @unknown default: break
            }
        }
    }

    /// 30 pt ink circle inside a 44 pt tap target.
    private func stepButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .heavy))
                .foregroundStyle(Theme.white)
                .frame(width: 30, height: 30)
                .background(Circle().fill(Theme.ink))
                .frame(width: 40, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Element row

/// One grade element: icon tile, name, weight, and its value (or "Add
/// score"). Tapping it reveals the element's entries for inline editing.
private struct ElementRow: View {
    let element: GradeElement
    let usesDirectSum: Bool
    @Binding var isExpanded: Bool

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
    }

    var body: some View {
        VStack(spacing: 0) {
            Button { isExpanded.toggle() } label: { summary }
                .buttonStyle(.plain)
                .accessibilityHint(isExpanded ? "Hides the entries" : "Shows the entries to edit")

            if isExpanded {
                Rectangle().fill(Theme.hairline).frame(height: 1.5)
                VStack(spacing: 0) {
                    ForEach(element.sortedEntries) { entry in
                        EntryRow(entry: entry, element: element)
                            .padding(.leading, 14)
                            // Same inset as the chevron above, so score boxes
                            // sit under the element's total.
                            .padding(.trailing, 14 + 12 + 14)
                            .padding(.vertical, 10)
                        if entry.persistentModelID != element.sortedEntries.last?.persistentModelID {
                            Rectangle().fill(Theme.hairline).frame(height: 1)
                                .padding(.leading, 54)
                        }
                    }
                    if element.entries.isEmpty {
                        Text("No entries — add some from Edit course.")
                            .popText(.caption)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                }
                .transition(.opacity)
            }
        }
        .background(shape.fill(Theme.white))
        .overlay(
            shape.strokeBorder(Theme.ink,
                               style: StrokeStyle(lineWidth: Theme.Border.card,
                                                  dash: element.hasGradedEntry ? [] : [6, 4]))
        )
        .clipShape(shape)
    }

    private var summary: some View {
        HStack(spacing: 12) {
            Image(systemName: element.iconName)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.textOn(Theme.elementColor(element)))
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Theme.elementColor(element)))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(element.displayName)
                    .font(PopFont.make(size: 15.5, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text(subtitle).popText(.caption)
                if element.isBelowMinimum, let minimum = element.minimumScore {
                    Label("Below the \(minimum.trimmedString) needed to pass", systemImage: "exclamationmark.triangle.fill")
                        .font(PopFont.make(size: 12, weight: .heavy))
                        .foregroundStyle(Theme.danger)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let value = element.displayValue {
                Text(value.trimmedString)
                    .font(PopFont.make(size: 22, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
                    .frame(width: 64)
            } else {
                Text("Add score")
                    .font(PopFont.make(size: 12.5, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Theme.lemon))
            }

            Image(systemName: "chevron.down")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(Theme.muted)
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                .accessibilityHidden(true)
        }
        .padding(EdgeInsets(top: 9, leading: 14, bottom: 9, trailing: 14))
        .frame(minHeight: 58)
        .contentShape(Rectangle())
    }

    /// "30% of grade · best 3 of 4 · min 40".
    private var subtitle: String {
        var parts: [String]
        if usesDirectSum {
            parts = ["added to total"]
        } else if element.bonus {
            parts = ["bonus, up to +\(element.weight.trimmedString)"]
        } else {
            parts = ["\(element.weight.trimmedString)% of grade"]
        }
        let count = element.entries.count
        if element.dropCount > 0 {
            parts.append("best \(max(count - element.dropCount, 1)) of \(count)")
        } else if element.isItemized {
            parts.append("own % per item")
        } else if count > 1 {
            parts.append("\(count) entries")
        }
        if let minimum = element.minimumScore, minimum > 0 {
            parts.append("min \(minimum.trimmedString)")
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Entry row

/// Fully inline-editable row: tapping the score, name, date, or status
/// edits it in place — no separate page.
struct EntryRow: View {
    @Bindable var entry: GradeEntry
    let element: GradeElement
    @State private var showingEdit = false
    @State private var showingStatus = false

    /// The auto-generated label ("Midterm 2") used when the entry has no custom name.
    private var autoLabel: String { element.label(for: entry) }

    /// Shows the resolved label as real (full-opacity) text rather than a
    /// greyed-out placeholder. Typing the auto label back clears the override.
    private var labelBinding: Binding<String> {
        Binding(
            get: { entry.customLabel ?? autoLabel },
            set: { newValue in
                let trimmed = newValue.trimmingCharacters(in: .whitespaces)
                entry.customLabel = (trimmed.isEmpty || trimmed == autoLabel) ? nil : newValue
            }
        )
    }

    private var scoreBinding: Binding<String> {
        Binding(
            get: { entry.score.map(\.trimmedString) ?? "" },
            set: { newValue in
                let cleaned = newValue.replacingOccurrences(of: ",", with: ".")
                if cleaned.isEmpty {
                    entry.score = nil
                } else if let v = Double(cleaned) {
                    // Direct-sum courses use raw point values that need no 0–100 cap.
                    let ceiling = (element.course?.usesDirectSum ?? false) ? 1000.0 : 100.0
                    entry.score = max(0, min(ceiling, v))
                }
            }
        )
    }

    private var dateBinding: Binding<Date> {
        Binding(
            get: { entry.dueDate ?? .now },
            set: { entry.dueDate = Calendar.current.startOfDay(for: $0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            mainRow
            if showingStatus {
                statusChoices
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .sheet(isPresented: $showingEdit) { EntryFormView(entry: entry) }
    }

    private var mainRow: some View {
        HStack(spacing: 12) {
            // The check button picks the status.
            Button { withAnimation(.snappy(duration: 0.2)) { showingStatus.toggle() } } label: {
                Image(systemName: entry.status.systemImage)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.statusColor(entry.status))
                    .frame(width: 32, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Status: \(entry.status.rawValue). Change status")

            // Everything else opens the same sheet as the Calendar tab.
            Button { showingEdit = true } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(entry.customLabel ?? autoLabel)
                                .font(PopFont.make(size: 15, weight: .heavy))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            if let weight = entry.weight, weight > 0 {
                                tag("\(weight.trimmedString)%")
                            }
                            if isDropped {
                                tag("dropped")
                            }
                        }
                        Text(entry.dueDate.map { $0.formatted(.dateTime.day().month(.abbreviated).year()) } ?? "No date")
                            .font(PopFont.make(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the details")

            TextField("–", text: scoreBinding)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.center)
                .font(PopFont.make(size: 22, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(entry.isGraded && !isDropped ? Theme.ink : Theme.muted)
                .strikethrough(isDropped)
                .frame(width: 64, height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.chip))
                .accessibilityLabel("Score")
        }
    }

    /// Pop-style status picker, shown under the row from the check button.
    private var statusChoices: some View {
        WrapLayout(spacing: 8) {
            ForEach(StudyStatus.allCases) { status in
                Button {
                    entry.status = status
                    withAnimation(.snappy(duration: 0.2)) { showingStatus = false }
                } label: {
                    PopChip(title: status.rawValue, isSelected: entry.status == status)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(entry.status == status ? .isSelected : [])
            }
        }
        .padding(.leading, 44)
        // Reach past the inset the element card keeps for its chevron column.
        .padding(.trailing, -38)
    }

    /// Graded, but not counting because of "best N of M".
    private var isDropped: Bool {
        element.droppedEntries.contains { $0.persistentModelID == entry.persistentModelID }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(PopFont.make(size: 11.5, weight: .heavy))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.chip))
    }
}
