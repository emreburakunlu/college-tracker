//
//  SemesterDetailView.swift
//  CollegeTracker
//
//  One semester: GPA hero with credits and graded count, the "active
//  semester" switch, and its courses.
//

import SwiftUI
import SwiftData

struct SemesterDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var semester: Semester
    @Query(sort: \Semester.order) private var allSemesters: [Semester]

    @State private var showingAddCourse    = false
    @State private var showingEditSemester = false
    @State private var showingImport = false
    @State private var pendingDelete: Course?

    private var isActive: Bool { semester.isActive == true }
    private var gradedCount: Int { semester.courses.filter { $0.letterGrade != nil }.count }

    private func setActive() {
        for s in allSemesters { s.isActive = false }
        semester.isActive = true
        try? context.save()
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Text(semester.name)
                    .popText(.screenTitle)
                    .accessibilityAddTraits(.isHeader)
                hero.padding(.vertical, 2)
                activeCard
                coursesSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
        }
        .background(Theme.paper.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showingAddCourse = true } label: {
                        Label("Add Course", systemImage: "plus")
                    }
                    Button { showingImport = true } label: {
                        Label("Import from Syllabus", systemImage: "doc.text.viewfinder")
                    }
                    Button { showingEditSemester = true } label: {
                        Label("Rename Semester", systemImage: "pencil")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                }
                .accessibilityLabel("More")
            }
        }
        .navigationDestination(for: Course.self) { CourseDetailView(course: $0) }
        .sheet(isPresented: $showingAddCourse)    { CourseFormView(semester: semester) }
        .sheet(isPresented: $showingEditSemester) { SemesterFormView(semester: semester) }
        .sheet(isPresented: $showingImport) { SyllabusImportView(semester: semester) }
        .confirmationDialog("Delete \(pendingDelete?.displayCode ?? "course")?",
                            isPresented: Binding(get: { pendingDelete != nil },
                                                 set: { if !$0 { pendingDelete = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let pendingDelete { context.delete(pendingDelete) }
                pendingDelete = nil
            }
        } message: {
            Text("All of its grades are deleted too.")
        }
    }

    // MARK: - Hero

    private var hero: some View {
        PopHeroCard(fill: Theme.mint, tilt: Theme.Tilt.courseHeader) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Semester GPA").font(PopTextStyle.meta.font)
                    Text(semester.gpa?.gpaString ?? "–")
                        .font(PopFont.make(size: 54, weight: .heavy))
                        .tracking(54 * -0.03)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    stat(semester.totalCredits.trimmedString, "credits")
                    stat("\(gradedCount)/\(semester.courses.count)", "graded")
                }
            }
            .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Semester GPA \(semester.gpa?.gpaString ?? "not available"), \(semester.totalCredits.trimmedString) credits, \(gradedCount) of \(semester.courses.count) graded")
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(value).font(PopFont.make(size: 22, weight: .heavy))
            Text(label).font(PopTextStyle.caption.font)
        }
    }

    // MARK: - Active switch

    private var activeCard: some View {
        PopCard {
            Toggle(isOn: Binding(get: { isActive }, set: { if $0 { setActive() } })) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Active semester").font(PopFont.make(size: 15, weight: .heavy)).foregroundStyle(Theme.ink)
                    Text(isActive ? "Shown on Home and used for quick add"
                                  : "Turn on to show it on Home")
                        .popText(.caption)
                }
            }
            .toggleStyle(.pop)
            // Turning one semester off without picking another isn't a state
            // the app has, so the switch only turns on.
            .disabled(isActive)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Import

    private var importCard: some View {
        Button { showingImport = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "doc.text.viewfinder")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.lemon))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Import from a syllabus").popText(.cardTitle)
                    Text("PDF or screenshots — read on your iPhone").popText(.caption)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).fill(Theme.lemonTint))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Theme.ink, style: StrokeStyle(lineWidth: Theme.Border.card, dash: [6, 4])))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    // MARK: - Courses

    private var coursesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            PopSectionHeader(title: "Courses", actionTitle: "Add course", action: { showingAddCourse = true })

            if semester.courses.isEmpty {
                Button { showingAddCourse = true } label: {
                    PopCard {
                        HStack(spacing: 12) {
                            Image(systemName: "books.vertical")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(Theme.ink)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("No courses yet").popText(.cardTitle)
                                Text("Tap to add a course to this semester.").popText(.caption)
                            }
                        }
                        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                    }
                }
                .buttonStyle(.plain)
            } else {
                ForEach(Array(semester.sortedCourses.enumerated()), id: \.element.id) { index, course in
                    NavigationLink(value: course) {
                        PopCourseRow(course: course, accentIndex: index)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button(role: .destructive) { pendingDelete = course } label: {
                            Label("Delete Course", systemImage: "trash")
                        }
                    }
                }
            }
            importCard
        }
    }
}
