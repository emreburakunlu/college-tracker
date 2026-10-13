//
//  SemesterDetailView.swift
//  CollegeTracker
//
//  Card-based semester detail view.
//

import SwiftUI
import SwiftData

struct SemesterDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var semester: Semester
    @Query(sort: \Semester.order) private var allSemesters: [Semester]

    @State private var showingAddCourse    = false
    @State private var showingEditSemester = false

    private func setActive() {
        for s in allSemesters { s.isActive = false }
        semester.isActive = true
        try? context.save()
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    activeToggleCard
                    summaryCard
                    coursesSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
        }
        .navigationTitle(semester.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showingAddCourse = true } label: {
                        Label("Add Course", systemImage: "plus")
                    }
                    Button { showingEditSemester = true } label: {
                        Label("Rename Semester", systemImage: "pencil")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .navigationDestination(for: Course.self) { CourseDetailView(course: $0) }
        .sheet(isPresented: $showingAddCourse)    { CourseFormView(semester: semester) }
        .sheet(isPresented: $showingEditSemester) { SemesterFormView(semester: semester) }
    }

    private var activeToggleCard: some View {
        Button(action: setActive) {
            AppCard {
                HStack(spacing: 12) {
                    let isActive = semester.isActive == true
                    ZStack {
                        Circle()
                            .fill(isActive ? Theme.success.opacity(0.16) : Theme.neutral.opacity(0.14))
                            .frame(width: 36, height: 36)
                        Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(isActive ? Theme.success : Theme.neutral)
                    }
                    Text(isActive ? "Active Semester" : "Set as Active Semester")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isActive ? Theme.success : .primary)
                    Spacer()
                }
                .padding(16)
                .animation(.easeInOut(duration: 0.2), value: semester.isActive)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Summary card

    private var summaryCard: some View {
        AppCard {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    MetricRing(
                        fraction:  (semester.gpa ?? 0) / 4.0,
                        label:     "Semester GPA",
                        valueText: semester.gpa?.gpaString ?? "—",
                        color:     semester.gpa.map(Theme.gpaColor) ?? Theme.neutral
                    )
                    Divider()
                    MetricRing(
                        fraction:  min(semester.totalCredits / 30.0, 1.0),
                        label:     "Credits",
                        valueText: semester.totalCredits.trimmedString,
                        color:     Theme.ringCredits
                    )
                    Divider()
                    let gradedCount = semester.courses.filter { $0.letterGrade != nil }.count
                    MetricRing(
                        fraction:  Double(gradedCount) / Double(max(semester.courses.count, 1)),
                        label:     "Graded",
                        valueText: "\(gradedCount)/\(semester.courses.count)",
                        color:     Theme.ringTerm
                    )
                }

                if semester.gpa != nil {
                    Divider()
                    HStack(spacing: 0) {
                        InfoPill(title: "Courses",    value: "\(semester.courses.count)")
                        Divider().frame(height: 28)
                        InfoPill(title: "Graded Cr.", value: semester.gradedCredits.trimmedString)
                        Divider().frame(height: 28)
                        InfoPill(title: "Scale",      value: "4.0")
                    }
                    .padding(.vertical, 14)
                }
            }
        }
    }

    // MARK: - Courses section

    private var coursesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Courses")
                    .font(.title3.weight(.bold))
                Spacer()
                Button { showingAddCourse = true } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                }
            }

            if semester.courses.isEmpty {
                AppCard {
                    VStack(spacing: 12) {
                        Image(systemName: "books.vertical")
                            .font(.system(size: 34))
                            .foregroundStyle(Theme.accent)
                        Text("No courses yet")
                            .font(.headline)
                        Text("Tap + to add a course to this semester")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(32)
                }
            } else {
                ForEach(semester.sortedCourses) { course in
                    NavigationLink(value: course) {
                        CourseCard(course: course)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) {
                            context.delete(course)
                        } label: {
                            Label("Delete Course", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Course card

struct CourseCard: View {
    let course: Course

    var body: some View {
        AppCard {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(
                            LinearGradient(colors: [Theme.accent.opacity(0.22),
                                                    Theme.accent2.opacity(0.14)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .frame(width: 52, height: 52)
                    VStack(spacing: 1) {
                        ForEach(course.badgeLines, id: \.self) { line in
                            Text(line)
                        }
                    }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 4)
                    .frame(width: 52, height: 52)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(course.name.isEmpty ? course.code : course.name)
                        .font(.headline)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        if !course.code.isEmpty && !course.name.isEmpty {
                            Text(course.code)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        if !course.instructor.isEmpty {
                            Text("·").foregroundStyle(.tertiary)
                            Text(course.instructor)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    HStack(spacing: 6) {
                        Text("\(course.credit.trimmedString) cr")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Theme.accent.opacity(0.12)))
                            .foregroundStyle(Theme.accent)
                        if let avg = course.currentAverage {
                            Text(course.usesDirectSum
                                 ? "\(avg.trimmedString) pts"
                                 : "avg \(avg.trimmedString)%")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    if let grade = course.letterGrade {
                        LetterBadge(grade: grade)
                    } else if let avg = course.currentAverage {
                        Text(String(format: "%.1f", avg))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(Theme.scoreColor(avg))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Theme.scoreColor(avg).opacity(0.12))
                            )
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(16)
        }
    }
}
