//
//  SettingsView.swift
//  CollegeTracker
//

import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query private var semesters: [Semester]
    @State private var showingResetConfirm = false
    @State private var showingReseedConfirm = false
    /// Flipping this back to false sends the app to the welcome flow again.
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // App info card
                        AppCard {
                            VStack(spacing: 0) {
                                HStack(spacing: 14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                                            .fill(Theme.brandGradient)
                                            .frame(width: 56, height: 56)
                                            .shadow(color: Theme.accent.opacity(0.35),
                                                    radius: 8, x: 0, y: 4)
                                        Image(systemName: "graduationcap.fill")
                                            .font(.system(size: 24))
                                            .foregroundStyle(.white)
                                    }
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("College Tracker")
                                            .font(.headline)
                                        Text("Iztech GPA & Grade Tracker")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text("Version 1.0")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                    Spacer()
                                }
                                .padding(18)

                                Divider()

                                HStack(spacing: 0) {
                                    InfoPill(title: "Semesters", value: "\(semesters.count)")
                                    Divider().frame(height: 28)
                                    InfoPill(title: "Courses",
                                             value: "\(semesters.flatMap { $0.courses }.count)")
                                    Divider().frame(height: 28)
                                    InfoPill(title: "Entries",
                                             value: "\(semesters.flatMap { $0.courses }.flatMap { $0.elements }.flatMap { $0.entries }.count)")
                                }
                                .padding(.vertical, 14)
                            }
                        }

                        // GPA scale reference card
                        AppCard {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("İztech GPA Scale")
                                    .font(.headline)
                                    .padding(18)
                                    .padding(.bottom, 0)

                                Divider()

                                let grades: [(LetterGrade, String)] = [
                                    (.aa, "90 – 100"), (.ba, "85 – 89"),
                                    (.bb, "75 – 84"), (.cb, "65 – 74"),
                                    (.cc, "60 – 64"), (.dc, "55 – 59"),
                                    (.dd, "50 – 54"), (.fd, "40 – 49"),
                                    (.ff, "0 – 39"),  (.na, "Absent"),
                                    (.s,  "Pass/Fail")
                                ]

                                ForEach(Array(grades.enumerated()), id: \.offset) { i, pair in
                                    let (grade, range) = pair
                                    HStack {
                                        LetterBadge(grade: grade)
                                        Text(range)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(grade.isPassFail ? "—" : grade.points.gpaString)
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(Theme.letterColor(grade))
                                    }
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 10)
                                    if i < grades.count - 1 {
                                        Divider().padding(.leading, 18)
                                    }
                                }
                                .padding(.bottom, 4)
                            }
                        }

                        // Data management card
                        AppCard {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Data")
                                    .font(.headline)
                                    .padding(18)
                                    .padding(.bottom, 0)

                                Divider()

                                Button {
                                    showingReseedConfirm = true
                                } label: {
                                    HStack {
                                        Label("Reload Sample Data", systemImage: "arrow.clockwise")
                                            .font(.subheadline)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(18)
                                }
                                .foregroundStyle(.primary)

                                Divider().padding(.leading, 18)

                                Button {
                                    hasCompletedOnboarding = false
                                } label: {
                                    HStack {
                                        Label("Replay Welcome", systemImage: "sparkles")
                                            .font(.subheadline)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(18)
                                }
                                .foregroundStyle(.primary)

                                Divider().padding(.leading, 18)

                                Button {
                                    showingResetConfirm = true
                                } label: {
                                    HStack {
                                        Label("Clear All Data", systemImage: "trash")
                                            .font(.subheadline)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(18)
                                }
                                .foregroundStyle(Theme.danger)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .confirmationDialog("Reload Sample Data?",
                                isPresented: $showingReseedConfirm,
                                titleVisibility: .visible) {
                Button("Reload", role: .destructive) {
                    MockDataSeeder.seed(context: context)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will delete all current data and replace it with sample data.")
            }
            .confirmationDialog("Clear All Data?",
                                isPresented: $showingResetConfirm,
                                titleVisibility: .visible) {
                Button("Clear", role: .destructive) {
                    try? context.delete(model: GradeEntry.self)
                    try? context.delete(model: GradeElement.self)
                    try? context.delete(model: Course.self)
                    try? context.delete(model: Semester.self)
                    try? context.save()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("All semesters, courses and grades will be permanently deleted.")
            }
        }
        .tint(Theme.accent)
    }
}
