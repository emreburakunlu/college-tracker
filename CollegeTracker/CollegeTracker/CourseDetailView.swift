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

    @State private var editingEntry: GradeEntry?
    @State private var showingEditCourse = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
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
        .sheet(item: $editingEntry)       { entry in EntryFormView(entry: entry) }
        .sheet(isPresented: $showingEditCourse) { CourseFormView(course: course) }
    }

    // MARK: - Header card

    private var courseHeaderCard: some View {
        AppCard {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.accent.opacity(0.12))
                            .frame(width: 56, height: 56)
                        Image(systemName: "books.vertical.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Theme.accent)
                    }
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
                    statCell(
                        label: "Current Avg",
                        value: course.currentAverage.map { "\($0.trimmedString)%" } ?? "—",
                        color: course.currentAverage.map(Theme.scoreColor) ?? .secondary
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
                        color: course.weightsAreComplete ? .green : .orange
                    )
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
                    ZStack {
                        Circle()
                            .fill(Theme.accent.opacity(0.12))
                            .frame(width: 36, height: 36)
                        Image(systemName: element.category.systemImage)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.accent)
                    }
                    Text(element.category.rawValue)
                        .font(.headline)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        if let avg = element.average {
                            Text("\(avg.trimmedString)%")
                                .font(.title3.weight(.bold).monospacedDigit())
                                .foregroundStyle(Theme.scoreColor(avg))
                        } else {
                            Text("—")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        Text("\(element.weight.trimmedString)% of grade")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(16)

                // Progress bar
                if let avg = element.average {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Theme.accent.opacity(0.10))
                            Rectangle()
                                .fill(Theme.scoreColor(avg).opacity(0.6))
                                .frame(width: geo.size.width * min(avg / 100.0, 1.0))
                                .animation(.easeInOut(duration: 0.5), value: avg)
                        }
                    }
                    .frame(height: 3)
                }

                Divider()

                // Entries
                VStack(spacing: 0) {
                    ForEach(element.sortedEntries) { entry in
                        Button { editingEntry = entry } label: {
                            EntryRow(label: element.label(for: entry), entry: entry)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 13)
                        }
                        .buttonStyle(.plain)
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

struct EntryRow: View {
    let label: String
    let entry: GradeEntry

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: entry.status.systemImage)
                .font(.system(size: 20))
                .foregroundStyle(Theme.statusColor(entry.status))
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                    .font(.subheadline.weight(.medium))
                if let due = entry.dueDate {
                    Label(due.formatted(date: .abbreviated, time: .omitted),
                          systemImage: "calendar")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.score.map { "\($0.trimmedString)" } ?? "—")
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundStyle(entry.isGraded
                        ? Theme.scoreColor(entry.score ?? 0)
                        : .secondary)
                Text("/100")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}
