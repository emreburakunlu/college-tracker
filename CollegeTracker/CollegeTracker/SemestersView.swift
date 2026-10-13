//
//  SemestersView.swift
//  CollegeTracker
//
//  Semesters — cumulative GPA hero, the current-semester prompt, and one
//  card per semester, newest first. Sketch: PopSemesters.dc.html.
//

import SwiftUI
import SwiftData

struct SemestersView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Semester.order) private var semesters: [Semester]
    @State private var showingAddSemester = false
    /// Semester to add a course to, from the current-semester prompt.
    @State private var addingCourseTo: Semester?
    @State private var importingTo: Semester?
    /// The prompt asks how to add the first course.
    @State private var promptSemester: Semester?
    @State private var pendingDelete: Semester?

    private var newestFirst: [Semester] { semesters.reversed() }

    /// The newest semester, when it has no courses yet — DESIGN.md's
    /// "current-semester prompt".
    private var emptyCurrent: Semester? {
        guard let newest = semesters.last, newest.courses.isEmpty else { return nil }
        return newest
    }

    /// Semesters whose every course already has a letter grade.
    private var doneCount: Int {
        semesters.filter { !$0.courses.isEmpty && $0.courses.allSatisfy { $0.letterGrade != nil } }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    PopScreenHeader(subtitle: "Your journey", title: "Semesters") {
                        Button { showingAddSemester = true } label: {
                            PopOutlinePill(title: "New", systemImage: "plus")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("New semester")
                    }

                    if !semesters.isEmpty {
                        cumulativeHero.padding(.vertical, 2)
                    }

                    if semesters.isEmpty {
                        emptyState
                    } else {
                        VStack(spacing: 10) {
                            ForEach(Array(newestFirst.enumerated()), id: \.element.id) { position, semester in
                                row(for: semester, position: position)
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .background(Theme.paper.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0)
                    .background(Theme.paper.ignoresSafeArea(edges: .top))
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Semester.self) { SemesterDetailView(semester: $0) }
            .sheet(isPresented: $showingAddSemester) {
                SemesterFormView(nextOrder: (semesters.map(\.order).max() ?? 0) + 1)
            }
            .sheet(item: $addingCourseTo) { CourseFormView(semester: $0) }
            .sheet(item: $importingTo) { SyllabusImportView(semester: $0) }
            .confirmationDialog("Add a course to \(promptSemester?.name ?? "this semester")",
                                isPresented: Binding(get: { promptSemester != nil },
                                                     set: { if !$0 { promptSemester = nil } }),
                                titleVisibility: .visible,
                                presenting: promptSemester) { semester in
                Button("Import from a syllabus") { importingTo = semester }
                Button("Add by hand") { addingCourseTo = semester }
            }
            .confirmationDialog("Delete \(pendingDelete?.name ?? "semester")?",
                                isPresented: Binding(get: { pendingDelete != nil },
                                                     set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let pendingDelete { context.delete(pendingDelete) }
                    pendingDelete = nil
                }
            } message: {
                Text("Its courses and grades are deleted too.")
            }
        }
        .tint(Theme.grape)
    }

    @ViewBuilder
    private func row(for semester: Semester, position: Int) -> some View {
        let number = (semesters.firstIndex { $0.persistentModelID == semester.persistentModelID } ?? 0) + 1
        Group {
            if semester.persistentModelID == emptyCurrent?.persistentModelID {
                Button { promptSemester = semester } label: {
                    CurrentSemesterPrompt(semester: semester)
                }
                .buttonStyle(.plain)
            } else {
                NavigationLink(value: semester) {
                    SemesterRow(semester: semester, number: number,
                                accent: Theme.courseAccent(position - (emptyCurrent == nil ? 0 : 1)))
                }
                .buttonStyle(.plain)
            }
        }
        .contextMenu {
            Button(role: .destructive) { pendingDelete = semester } label: {
                Label("Delete Semester", systemImage: "trash")
            }
        }
    }

    // MARK: - Cumulative hero

    private var cumulativeHero: some View {
        let gpa = GPACalculator.cumulative(semesters)
        return PopHeroCard(fill: Theme.grape, tilt: -1) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Cumulative GPA").font(PopTextStyle.meta.font)
                    Text(gpa?.gpaString ?? "–")
                        .font(PopFont.make(size: 54, weight: .heavy))
                        .tracking(54 * -0.03)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(doneCount)").font(PopFont.make(size: 26, weight: .heavy))
                    Text(doneCount == 1 ? "semester done" : "semesters done")
                        .font(PopTextStyle.caption.font)
                }
            }
            .foregroundStyle(Theme.white)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cumulative GPA \(gpa?.gpaString ?? "not available"), \(doneCount) semesters done")
    }

    private var emptyState: some View {
        Button { showingAddSemester = true } label: {
            PopCard {
                HStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No semesters yet").popText(.cardTitle)
                        Text("Tap New to add your first semester.").popText(.caption)
                    }
                }
                .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Semester row

private struct SemesterRow: View {
    let semester: Semester
    let number: Int
    let accent: Color

    var body: some View {
        PopCard {
            HStack(spacing: 12) {
                Text("\(number)")
                    .font(PopFont.make(size: 18, weight: .heavy))
                    .foregroundStyle(accent == Theme.grape ? Theme.white : Theme.ink)
                    .frame(width: 50, height: 50)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous).fill(accent))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(semester.name)
                        .font(PopFont.make(size: 16.5, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Text(subtitle).popText(.caption).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 0) {
                    Text(semester.gpa?.gpaString ?? "–")
                        .font(PopFont.make(size: 24, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                    Text("GPA").font(PopFont.make(size: 11.5, weight: .semibold)).foregroundStyle(Theme.muted)
                }
            }
            .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        }
        .accessibilityElement(children: .combine)
    }

    /// "Semester 4 · 7 courses" (+ "· active").
    private var subtitle: String {
        let count = semester.courses.count
        var parts = ["Semester \(number)", "\(count) course\(count == 1 ? "" : "s")"]
        if semester.isActive == true { parts.append("active") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Current-semester prompt

private struct CurrentSemesterPrompt: View {
    let semester: Semester

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
        HStack(spacing: 12) {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 50, height: 50)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous).fill(Theme.lemon))
            VStack(alignment: .leading, spacing: 2) {
                Text(semester.name)
                    .font(PopFont.make(size: 16.5, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Text("This is now — add your courses").popText(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("NOW")
                .font(PopFont.make(size: 12, weight: .heavy))
                .foregroundStyle(Theme.lemon)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Theme.ink))
        }
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .background(shape.fill(Theme.lemonTint))
        .overlay(shape.strokeBorder(Theme.ink, style: StrokeStyle(lineWidth: Theme.Border.card, dash: [6, 4])))
        .contentShape(shape)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Add a course to \(semester.name)")
    }
}
