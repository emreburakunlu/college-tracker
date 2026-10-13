//
//  UserProfile.swift
//  CollegeTracker
//
//  The single stored record describing who is using the app. Created during
//  onboarding and editable afterwards from the avatar on the dashboard.
//
//  There is only ever one UserProfile row. `UserProfile.current(in:)` fetches
//  it and creates an empty one on first access, so callers never deal with nil.
//
//  Note: the profile deliberately lives outside MockDataSeeder's reset — the
//  seeder only clears Semester / Course / GradeElement / GradeEntry, so
//  reloading sample data never wipes who you are.
//

import Foundation
import SwiftData
import SwiftUI
import UIKit

@Model
final class UserProfile {
    var name: String
    var school: String
    var department: String
    var studentID: String
    /// Year the degree started, e.g. 2024. Zero means "not set".
    var startYear: Int
    /// JPEG data for a chosen avatar photo; nil = fall back to initials.
    var avatarData: Data?
    var createdAt: Date

    init(name: String = "",
         school: String = "",
         department: String = "",
         studentID: String = "",
         startYear: Int = 0,
         avatarData: Data? = nil) {
        self.name = name
        self.school = school
        self.department = department
        self.studentID = studentID
        self.startYear = startYear
        self.avatarData = avatarData
        self.createdAt = .now
    }
}

// MARK: - Access

extension UserProfile {

    /// The one and only profile, created empty if it doesn't exist yet.
    @discardableResult
    static func current(in context: ModelContext) -> UserProfile {
        let existing = (try? context.fetch(FetchDescriptor<UserProfile>())) ?? []
        if let first = existing.first {
            // Defensive: if duplicates ever appear, keep the oldest and drop the rest.
            for extra in existing.dropFirst() { context.delete(extra) }
            return first
        }
        let fresh = UserProfile()
        context.insert(fresh)
        return fresh
    }
}

// MARK: - Display helpers

extension UserProfile {

    var hasName: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    /// "Emre Burak Ünlü" → "EÜ". Falls back to a person glyph when empty.
    var initials: String {
        let parts = name
            .split(separator: " ")
            .map(String.init)
            .filter { !$0.isEmpty }
        guard let first = parts.first else { return "" }
        if parts.count == 1 { return String(first.prefix(1)).uppercased() }
        return (String(first.prefix(1)) + String(parts[parts.count - 1].prefix(1))).uppercased()
    }

    /// Just the given name, for greetings.
    var firstName: String {
        name.split(separator: " ").first.map(String.init) ?? ""
    }

    /// "Computer Engineering · İztech" — whichever halves are filled in.
    var subtitle: String {
        [department, school]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// "3rd year" based on the start year, or nil when it isn't set.
    var yearOfStudy: String? {
        guard startYear > 0 else { return nil }
        let now = Calendar.current.component(.year, from: .now)
        let month = Calendar.current.component(.month, from: .now)
        // Academic years roll over in September.
        let completed = now - startYear + (month >= 9 ? 1 : 0)
        guard completed >= 1 else { return nil }
        return "\(ordinal(completed)) year"
    }

    private func ordinal(_ n: Int) -> String {
        switch n {
        case 1:  return "1st"
        case 2:  return "2nd"
        case 3:  return "3rd"
        default: return "\(n)th"
        }
    }
}

// MARK: - Avatar

/// Circular avatar: the chosen photo if there is one, otherwise initials on a
/// brand gradient, otherwise a person glyph.
struct AvatarView: View {
    let profile: UserProfile?
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(Theme.brandGradient)

            if let data = profile?.avatarData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let initials = profile?.initials, !initials.isEmpty {
                Text(initials)
                    .font(.system(size: size * 0.40, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.44))
                    .foregroundStyle(Color.white.opacity(0.9))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
        .shadow(color: Theme.accent.opacity(0.30), radius: 5, x: 0, y: 2)
    }
}
