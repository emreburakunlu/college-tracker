//
//  ProfileView.swift
//  CollegeTracker
//
//  The profile sheet, opened from the avatar on Home and the profile card in
//  Settings. Edit who you are in place, plus a quick academic snapshot.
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

    private var cumulativeGPA: Double? { GPACalculator.cumulative(semesters) }
    private var courseCount: Int { semesters.flatMap(\.courses).count }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    VStack(spacing: 12) {
                        PopTextField(label: "Your name", placeholder: "Emre Burak Ünlü", text: $profile.name)
                        PopTextField(label: "School", placeholder: "İztech", text: $profile.school)
                        PopTextField(label: "Department", placeholder: "Computer Engineering", text: $profile.department)
                        PopTextField(label: "Student ID", placeholder: "270201234", text: $profile.studentID,
                                     capitalization: .never, keyboard: .numberPad)
                    }
                    StartYearChips(year: $profile.startYear)
                    snapshot
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.paper.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { save() }
                        .font(PopFont.make(size: 16, weight: .heavy))
                }
            }
            .onChange(of: photoItem) { _, item in
                loadPhoto(item)
            }
        }
        .tint(Theme.grape)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                PopAvatar(profile: profile, size: 78)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Theme.tangerine))
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.button))
                            .offset(x: 2, y: 2)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose a profile photo")

            VStack(alignment: .leading, spacing: 3) {
                Text("Your profile")
                    .popText(.screenTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if profile.avatarData != nil {
                    Button("Remove photo") { profile.avatarData = nil }
                        .font(PopFont.make(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.danger)
                } else if let year = profile.yearOfStudy {
                    Text(year).popText(.caption)
                }
            }
        }
    }

    // MARK: - Snapshot

    private var snapshot: some View {
        VStack(alignment: .leading, spacing: 8) {
            PopSectionLabel(title: "Academic snapshot")
            HStack(spacing: 10) {
                tile(cumulativeGPA?.gpaString ?? "–", "GPA", Theme.grape, Theme.white)
                tile(GPACalculator.gradedCredits(semesters).trimmedString, "Credits", Theme.mint, Theme.ink)
                tile("\(courseCount)", "Courses", Theme.lemon, Theme.ink)
                tile("\(semesters.count)", "Terms", Theme.lilac, Theme.ink)
            }
        }
    }

    private func tile(_ value: String, _ label: String, _ fill: Color, _ text: Color) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(PopFont.make(size: 20, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label).font(PopFont.make(size: 11.5, weight: .semibold))
        }
        .foregroundStyle(text)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous).fill(fill))
        .accessibilityElement(children: .combine)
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
        try? context.save()
        dismiss()
    }
}

// MARK: - Start year chips

/// "STARTED IN" — the last few years as chips; the chosen one is mint.
/// Tapping the chosen year again clears it. Used here and in onboarding.
struct StartYearChips: View {
    @Binding var year: Int

    private var years: [Int] {
        let now = Calendar.current.component(.year, from: .now)
        var list = Array((now - 4)...now)
        // Keep an older saved year visible rather than silently hiding it.
        if year > 0, !list.contains(year) { list.insert(year, at: 0) }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("STARTED IN")
                .font(PopFont.make(size: 13, weight: .heavy))
                .tracking(13 * 0.04)
                .foregroundStyle(Theme.muted)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(years, id: \.self) { y in
                        let selected = y == year
                        Button { year = selected ? 0 : y } label: {
                            Text(String(y))
                                .font(PopFont.make(size: 16, weight: .heavy))
                                .foregroundStyle(selected ? Theme.ink : Theme.muted)
                                .frame(width: 70, height: 44)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(selected ? Theme.mint : Theme.chip))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(selected ? Theme.ink : .clear, lineWidth: Theme.Border.card))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Started in \(y)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 1)
            }
        }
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
