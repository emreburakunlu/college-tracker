//
//  TosselApp.swift
//  Tossel
//

import SwiftUI
import SwiftData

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
            return
        }
        #endif
        do {
            container = try ModelContainer(
                for: Semester.self, Course.self, GradeElement.self, GradeEntry.self,
                    UserProfile.self
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Group {
                    if showsPopGallery {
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
