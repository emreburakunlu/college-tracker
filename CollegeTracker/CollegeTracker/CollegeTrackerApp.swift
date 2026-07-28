//
//  CollegeTrackerApp.swift
//  CollegeTracker
//

import SwiftUI
import SwiftData

@main
struct CollegeTrackerApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: Semester.self, Course.self, GradeElement.self, GradeEntry.self
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .onAppear {
                    let ctx = container.mainContext
                    let descriptor = FetchDescriptor<Semester>()
                    let existing = (try? ctx.fetch(descriptor)) ?? []
                    if existing.isEmpty {
                        MockDataSeeder.seed(context: ctx)
                    }
                }
        }
        .modelContainer(container)
    }
}
