//
//  SemestersView.swift
//  CollegeTracker
//
//  Full semester list — previously embedded in RootView.
//

import SwiftUI
import SwiftData

struct SemestersView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Semester.order) private var semesters: [Semester]
    @State private var showingAddSemester = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        if semesters.isEmpty {
                            AppCard {
                                VStack(spacing: 14) {
                                    Image(systemName: "calendar.badge.plus")
                                        .font(.system(size: 38))
                                        .foregroundStyle(Theme.accent)
                                    Text("No semesters yet")
                                        .font(.headline)
                                    Text("Tap + to add your first semester")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(36)
                            }
                        } else {
                            ForEach(semesters) { semester in
                                NavigationLink(value: semester) {
                                    SemesterCard(semester: semester)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        context.delete(semester)
                                    } label: {
                                        Label("Delete Semester", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Semesters")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingAddSemester = true } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .navigationDestination(for: Semester.self) { SemesterDetailView(semester: $0) }
            .sheet(isPresented: $showingAddSemester) {
                SemesterFormView(nextOrder: (semesters.map(\.order).max() ?? 0) + 1)
            }
        }
        .tint(Theme.accent)
    }
}

// MARK: - Semester card

struct SemesterCard: View {
    let semester: Semester

    var body: some View {
        AppCard {
            HStack(spacing: 16) {
                GPARing(gpa: semester.gpa, size: 72, lineWidth: 8)

                VStack(alignment: .leading, spacing: 6) {
                    Text(semester.name)
                        .font(.headline)
                    Text("\(semester.courses.count) course\(semester.courses.count == 1 ? "" : "s") · \(semester.totalCredits.trimmedString) credits")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    let gradedCourses = semester.sortedCourses
                        .filter { $0.letterGrade != nil }
                        .prefix(4)
                    if !gradedCourses.isEmpty {
                        HStack(spacing: 5) {
                            ForEach(Array(gradedCourses)) { c in
                                Text(c.letterGrade?.rawValue ?? "")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(c.letterGrade.map(Theme.letterColor) ?? .secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        RoundedRectangle(cornerRadius: 5)
                                            .fill((c.letterGrade.map(Theme.letterColor) ?? Color.secondary).opacity(0.12))
                                    )
                            }
                            let total = semester.courses.filter { $0.letterGrade != nil }.count
                            if total > 4 {
                                Text("+\(total - 4)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(18)
        }
    }
}
