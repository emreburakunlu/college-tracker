//
//  ProfileView.swift
//  CollegeTracker
//
//  The account page, opened from the avatar in the dashboard header.
//  Shows who you are plus a quick academic snapshot, and lets you edit
//  everything in place.
//

import SwiftUI
import SwiftData
import PhotosUI
import UIKit

struct ProfileView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Semester.order) private var semesters: [Semester]

    @Bindable var profile: UserProfile

    @State private var photoItem: PhotosPickerItem?
    @State private var startYearText = ""

    private var cumulativeGPA: Double? { GPACalculator.cumulative(semesters) }
    private var courseCount: Int { semesters.flatMap(\.courses).count }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        headerCard
                        detailsCard
                        snapshotCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { save() }
                        .fontWeight(.semibold)
                }
            }
            .onAppear {
                startYearText = profile.startYear > 0 ? "\(profile.startYear)" : ""
            }
            .onChange(of: photoItem) { _, item in
                loadPhoto(item)
            }
        }
        .tint(Theme.accent)
    }

    // MARK: - Header

    private var headerCard: some View {
        AppCard {
            VStack(spacing: 14) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    ZStack(alignment: .bottomTrailing) {
                        AvatarView(profile: profile, size: 96)
                        ZStack {
                            Circle()
                                .fill(Theme.card)
                                .frame(width: 30, height: 30)
                            Image(systemName: "camera.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }
                        .shadow(color: Theme.shadow.opacity(0.18), radius: 3, y: 1)
                    }
                }
                .buttonStyle(.plain)

                VStack(spacing: 4) {
                    Text(profile.hasName ? profile.name : "Add your name")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(profile.hasName ? .primary : .secondary)
                    if !profile.subtitle.isEmpty {
                        Text(profile.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    if let year = profile.yearOfStudy {
                        Text(year)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.accent.opacity(0.14)))
                            .foregroundStyle(Theme.accent)
                            .padding(.top, 2)
                    }
                }

                if profile.avatarData != nil {
                    Button("Remove photo") { profile.avatarData = nil }
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .padding(.horizontal, 18)
        }
    }

    // MARK: - Editable details

    private var detailsCard: some View {
        AppCard {
            VStack(spacing: 0) {
                cardTitle("Details")
                Divider()
                field("Name", "Emre Burak Ünlü", text: $profile.name,
                      capitalization: .words)
                Divider().padding(.leading, 18)
                field("School", "İztech", text: $profile.school,
                      capitalization: .words)
                Divider().padding(.leading, 18)
                field("Department", "Computer Engineering", text: $profile.department,
                      capitalization: .words)
                Divider().padding(.leading, 18)
                field("Student ID", "270201234", text: $profile.studentID,
                      capitalization: .never)
                Divider().padding(.leading, 18)
                field("Start year", "2024", text: $startYearText,
                      capitalization: .never, keyboard: .numberPad)
            }
        }
    }

    // MARK: - Read-only snapshot

    private var snapshotCard: some View {
        AppCard {
            VStack(spacing: 0) {
                cardTitle("Academic Snapshot")
                Divider()
                HStack(spacing: 0) {
                    InfoPill(title: "GPA", value: cumulativeGPA?.gpaString ?? "—")
                    Divider().frame(height: 28)
                    InfoPill(title: "Credits",
                             value: GPACalculator.gradedCredits(semesters).trimmedString)
                    Divider().frame(height: 28)
                    InfoPill(title: "Courses", value: "\(courseCount)")
                    Divider().frame(height: 28)
                    InfoPill(title: "Terms", value: "\(semesters.count)")
                }
                .padding(.vertical, 16)
            }
        }
    }

    // MARK: - Building blocks

    private func cardTitle(_ text: String) -> some View {
        HStack {
            Text(text).font(.headline)
            Spacer()
        }
        .padding(18)
    }

    private func field(_ label: String,
                       _ placeholder: String,
                       text: Binding<String>,
                       capitalization: TextInputAutocapitalization,
                       keyboard: UIKeyboardType = .default) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 104, alignment: .leading)
            TextField(placeholder, text: text)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
                .keyboardType(keyboard)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
    }

    // MARK: - Actions

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data),
               // Downscale before storing — a full-resolution photo in the
               // database would be megabytes for a 96pt circle.
               let jpeg = image.resizedTo(maxDimension: 512).jpegData(compressionQuality: 0.8) {
                profile.avatarData = jpeg
            }
        }
    }

    private func save() {
        profile.name       = profile.name.trimmingCharacters(in: .whitespaces)
        profile.school     = profile.school.trimmingCharacters(in: .whitespaces)
        profile.department = profile.department.trimmingCharacters(in: .whitespaces)
        profile.studentID  = profile.studentID.trimmingCharacters(in: .whitespaces)
        profile.startYear  = Int(startYearText.trimmingCharacters(in: .whitespaces)) ?? 0
        try? context.save()
        dismiss()
    }
}

// MARK: - Image helper

extension UIImage {
    /// Aspect-preserving downscale so the longest edge is at most `maxDimension`.
    func resizedTo(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return self }
        let scale = maxDimension / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return UIGraphicsImageRenderer(size: target).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
