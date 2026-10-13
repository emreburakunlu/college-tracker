//
//  MainTabView.swift
//  CollegeTracker
//
//  Root tab controller — Home, Calendar, Semesters, Settings.
//

import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0

    init() {
        // Tab and nav bars are UIKit under the hood, so they need the palette
        // applied explicitly — otherwise they stay stock grey and clash with
        // the warm cream backgrounds.
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = UIColor(Theme.card)
        UITabBar.appearance().standardAppearance   = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithTransparentBackground()
        navAppearance.backgroundColor = UIColor(Theme.backgroundDeep)
        UINavigationBar.appearance().standardAppearance   = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance    = navAppearance
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            RootView(selectedTab: $selectedTab)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)

            CalendarView()
                .tabItem {
                    Label("Calendar", systemImage: "calendar")
                }
                .tag(1)

            SemestersView()
                .tabItem {
                    Label("Semesters", systemImage: "graduationcap.fill")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(3)
        }
        .tint(Theme.accent)
    }
}
