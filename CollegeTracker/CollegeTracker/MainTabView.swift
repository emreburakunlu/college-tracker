//
//  MainTabView.swift
//  CollegeTracker
//
//  Root tab controller — Home, Calendar, Semesters, Settings — under the
//  floating Pop tab bar.
//
//  All four tabs stay alive in a ZStack (only the selected one is visible)
//  so each keeps its own navigation stack and scroll position, the way a
//  system TabView would.
//

import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: PopTab = .home
    /// Tabs currently showing a screen that hides the bar (see PopTabBarHiddenKey).
    @State private var barHiddenTabs: Set<PopTab> = []

    init() {
        // Navigation bars are UIKit under the hood, so they need the palette
        // applied explicitly to sit on the paper background.
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithTransparentBackground()
        navAppearance.backgroundColor = UIColor(Theme.paper)
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor(Theme.ink)]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor(Theme.ink)]
        UINavigationBar.appearance().standardAppearance   = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance    = navAppearance
    }

    var body: some View {
        GeometryReader { geo in
            // How far the floating bar reaches above the bottom safe area.
            // Scroll views get it as an extra content margin (that reaches
            // through every NavigationStack, unlike a safe-area inset), and
            // Home reads it to place the "+" above the bar.
            let lift = max(Theme.TabBar.clearance - geo.safeAreaInsets.bottom, 0)

            ZStack {
                ForEach(PopTab.allCases) { tab in
                    let tabLift = barHiddenTabs.contains(tab) ? 0 : lift
                    content(for: tab)
                        .contentMargins(.bottom, tabLift + 12, for: .scrollContent)
                        .environment(\.popTabBarLift, tabLift)
                        .onPreferenceChange(PopTabBarHiddenKey.self) { hidden in
                            withAnimation(.easeInOut(duration: 0.2)) {
                                if hidden { barHiddenTabs.insert(tab) } else { barHiddenTabs.remove(tab) }
                            }
                        }
                        .opacity(selectedTab == tab ? 1 : 0)
                        .allowsHitTesting(selectedTab == tab)
                        .accessibilityHidden(selectedTab != tab)
                }
            }
            .overlay(alignment: .bottom) {
                if !barHiddenTabs.contains(selectedTab) {
                    // Measured from the screen edge, not the safe area: on a
                    // home-indicator phone this pulls the bar 8 pt into it.
                    PopTabBar(selection: $selectedTab)
                        .padding(.horizontal, Theme.TabBar.sideInset)
                        .padding(.bottom, Theme.TabBar.bottomInset - geo.safeAreaInsets.bottom)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .background(Theme.paper.ignoresSafeArea())
        .tint(Theme.grape)
    }

    @ViewBuilder
    private func content(for tab: PopTab) -> some View {
        switch tab {
        case .home:      RootView(selectedTab: $selectedTab)
        case .calendar:  CalendarView()
        case .semesters: SemestersView()
        case .settings:  SettingsView()
        }
    }
}
