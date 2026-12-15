//
//  TosselApp.swift
//  Tossel
//

import SwiftUI
import SwiftData
import os

@main
struct TosselApp: App {
    let container: ModelContainer

    /// Set once the welcome flow has been completed. Until then the app opens
    /// straight into onboarding — sample data is no longer seeded implicitly,
    /// because the last onboarding step lets you choose.
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    /// The cap-toss opening screen, shown on every cold launch.
    @State private var showingSplash = TosselApp.splashEnabled

    init() {
        CaretAtEnd.install()
        #if DEBUG
        if DebugDemoStore.isEnabled, let demo = try? DebugDemoStore.makeContainer() {
            container = demo
            storeFailed = false
            return
        }
        #endif
        let schema = Schema([Semester.self, Course.self, GradeElement.self, GradeEntry.self, UserProfile.self])
        do {
            container = try ModelContainer(for: schema)
            storeFailed = false
        } catch {
            // Never crash on launch and never delete the user's data: open an empty
            // in-memory store and show a notice instead. The on-disk store is left
            // untouched, so an update that fixes the cause can still read it.
            Self.log.error("Failed to open the data store: \(String(describing: error), privacy: .public)")
            storeFailed = true
            do {
                container = try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            } catch {
                fatalError("Failed to create even an in-memory ModelContainer: \(error)")
            }
        }
    }

    /// True when the on-disk store could not be opened and the app runs on an empty in-memory store.
    private let storeFailed: Bool
    private static let log = Logger(subsystem: "com.emre.CollegeTracker", category: "Store")

    var body: some Scene {
        WindowGroup {
            ZStack {
                Group {
                    if storeFailed {
                        StoreErrorView()
                    } else if showsPopGallery {
                        debugGallery
                    } else if hasCompletedOnboarding {
                        MainTabView()
                            .transition(.opacity)
                    } else {
                        OnboardingView()
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: hasCompletedOnboarding)

                if showingSplash {
                    SplashView {
                        withAnimation(.easeOut(duration: 0.45)) { showingSplash = false }
                    }
                    .transition(.opacity)
                    .zIndex(1)
                }
            }
            // Pop is light-only until a dark palette is designed.
            .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }

    // Launch with `-skipSplash YES` (debug builds only) to skip the opening screen.
    private static var splashEnabled: Bool {
        #if DEBUG
        !UserDefaults.standard.bool(forKey: "skipSplash") && !UserDefaults.standard.bool(forKey: "popGallery")
        #else
        true
        #endif
    }

    // Launch with `-popGallery YES` (debug builds only) to check the Pop components.
    private var showsPopGallery: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "popGallery")
        #else
        false
        #endif
    }

    @ViewBuilder private var debugGallery: some View {
        #if DEBUG
        PopGallery()
        #endif
    }
}

/// Shown instead of the app when the saved data could not be opened.
private struct StoreErrorView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Couldn't open your data", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Tossel couldn't read its saved courses and grades. Nothing was deleted. Close the app and open it again, or check the App Store for an update.")
        }
    }
}
