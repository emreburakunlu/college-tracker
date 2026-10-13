//
//  CourseDetailView.swift
//  CollegeTracker
//
//  Card-based course detail: header stats + per-element cards with
//  progress bar and entry rows.
//

import SwiftUI
import SwiftData

struct CourseDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var course: Course

    @State private var showingEditCourse = false

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    courseHeaderCard
                    if course.elements.isEmpty {
                        emptyElementsCard
                    } else {
                        ForEach(course.sortedElements) { element in
                            elementCard(element)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle(course.displayCode)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingEditCourse = true } label: {
                    Image(systemName: "slider.horizontal.3")
                }
            }
        }
        .sheet(isPresented: $showingEditCourse) { CourseFormView(course: course) }
    }

    // MARK: - Header card

    private var courseHeaderCard: some View {
        AppCard {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 14) {
                    IconTile(systemImage: "books.vertical.fill", size: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(course.name.isEmpty ? course.code : course.name)
                            .font(.title3.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) {
                            if !course.instructor.isEmpty {
                                Label(course.instructor, systemImage: "person")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Label("\(course.credit.trimmedString) credits", systemImage: "number")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    LetterBadge(grade: course.letterGrade)
                }
                .padding(18)

                Divider()

                HStack(spacing: 0) {
                    if course.usesDirectSum {
                        statCell(
                            label: "Points",
                            value: course.directTotal?.trimmedString ?? "—",
                            color: course.directTotal.map(Theme.scoreColor) ?? Theme.neutral
                        )
                        Divider().frame(height: 36)
                        statCell(
                            label: "Graded",
                            value: "\(course.gradedEntryCount)/\(course.entryCount)",
                            color: .secondary
                        )
                        Divider().frame(height: 36)
                        statCell(
                            label: "Scoring",
                            value: "Sum",
                            color: Theme.accent
                        )
                    } else {
                        statCell(
                            label: "Current Avg",
                            value: course.currentAverage.map { "\($0.trimmedString)%" } ?? "—",
                            color: course.currentAverage.map(Theme.scoreColor) ?? Theme.neutral
                        )
                        Divider().frame(height: 36)
                        statCell(
                            label: "Projected",
                            value: course.projectedGrade.map { "\($0.trimmedString)%" } ?? "—",
                            color: .secondary
                        )
                        Divider().frame(height: 36)
                        statCell(
                            label: "Weight",
                            value: "\(course.totalWeight.trimmedString)%",
                            color: course.weightsAreComplete ? Theme.success : Theme.warning
                        )
                    }
                }
                .padding(.vertical, 14)
            }
        }
    }

    private func statCell(label: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Empty elements

    private var emptyElementsCard: some View {
        AppCard {
            VStack(spacing: 14) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 36))
                    .foregroundStyle(Theme.accent)
                Text("No grade elements yet")
                    .font(.headline)
                Text("Tap the slider icon to add Finals, Midterms, Quizzes and more.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Add Elements") { showingEditCourse = true }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }
            .frame(maxWidth: .infinity)
            .padding(32)
        }
    }

    // MARK: - Element card

    @ViewBuilder
    private func elementCard(_ element: GradeElement) -> some View {
        AppCard {
            VStack(spacing: 0) {
                // Header row
                HStack(spacing: 12) {
                    IconTile(systemImage: element.category.systemImage, size: 38)
                    Text(element.category.rawValue)
                        .font(.headline)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        if let value = element.displayValue {
                            // Raw point totals don't sit on the 0–100 scale, so
                            // grading them with the score colour ramp would mislead.
                            Text(course.usesDirectSum ? value.trimmedString : "\(value.trimmedString)%")
                                .font(.title3.weight(.bold).monospacedDigit())
                                .foregroundStyle(course.usesDirectSum
                                                 ? Theme.accent
                                                 : Theme.scoreColor(value))
                        } else {
                            Text("—")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        Text(course.usesDirectSum
                             ? "added to total"
                             : "\(element.weight.trimmedString)% of grade")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)

                // Progress bar
                if let avg = element.average, !course.usesDirectSum {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.neutral.opacity(0.16))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Theme.scoreColor(avg).opacity(0.65),
                                                 Theme.scoreColor(avg)],
                                        startPoint: .leading, endPoint: .trailing)
                                )
                                .frame(width: geo.size.width * min(avg / 100.0, 1.0))
                                .animation(.easeInOut(duration: 0.5), value: avg)
                        }
                    }
                    .frame(height: 6)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                }

                Divider()

                // Entries
                VStack(spacing: 0) {
                    ForEach(element.sortedEntries) { entry in
                        EntryRow(entry: entry, element: element)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 13)
                        if entry.persistentModelID != element.sortedEntries.last?.persistentModelID {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Entry row

/// Fully inline-editable row: tapping the score, name, date, or status
/// edits it in place — no separate page.
struct EntryRow: View {
    @Bindable var entry: GradeEntry
    let element: GradeElement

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
        HStack(spacing: 14) {
            Menu {
                Picker("Status", selection: Binding(
                    get: { entry.status },
                    set: { entry.status = $0 }
                )) {
                    ForEach(StudyStatus.allCases) { s in
                        Label(s.rawValue, systemImage: s.systemImage).tag(s)
                    }
                }
            } label: {
                Image(systemName: entry.status.systemImage)
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.statusColor(entry.status))
                    .frame(width: 26)
            }
            .menuStyle(.borderlessButton)

            VStack(alignment: .leading, spacing: 3) {
                TextField(autoLabel, text: labelBinding)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                DatePicker("", selection: dateBinding, displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .fixedSize()
                    .scaleEffect(0.9, anchor: .leading)
            }

            Spacer()

            TextField("—", text: scoreBinding)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(entry.isGraded
                    ? Theme.scoreColor(entry.score ?? 0)
                    : .secondary)
                .frame(width: 64)
        }
        .contentShape(Rectangle())
    }
}
