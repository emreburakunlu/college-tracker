//
//  PopGallery.swift
//  CollegeTracker
//
//  Debug-only sheet of every Pop component, for checking them against the
//  sketches. Launch with `-popGallery YES` to open the app straight into it.
//

#if DEBUG
import SwiftUI

struct PopGallery: View {
    @State private var tab: PopTab = .home
    @State private var chip = 1

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Pop gallery").popText(.screenTitle)

                HStack(spacing: 12) {
                    PopHeroCard(fill: Theme.grape, tilt: Theme.Tilt.cumulative) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Cumulative GPA").font(PopTextStyle.meta.font)
                            Text("3.36").popText(.hero, color: Theme.white)
                            PopProgressBar(fraction: 0.84, track: .white.opacity(0.28), fill: Theme.lemon)
                                .padding(.top, 8)
                            Text("out of 4.00").font(PopTextStyle.caption.font)
                        }
                        .foregroundStyle(Theme.white)
                    }
                    PopHeroCard(fill: Theme.mint, tilt: Theme.Tilt.term) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("This term").font(PopTextStyle.meta.font)
                            Text("3.25").popText(.hero)
                            PopProgressBar(fraction: 0.81, track: Theme.ink.opacity(0.18), fill: Theme.ink)
                                .padding(.top, 8)
                            Text("Spring 2025/26").font(PopTextStyle.caption.font)
                        }
                        .foregroundStyle(Theme.ink)
                    }
                }

                PopSectionHeader(title: "Section title", actionTitle: "See all 4", action: {})

                PopCard {
                    HStack(spacing: 12) {
                        Text("CE\n212")
                            .font(PopFont.make(size: 13))
                            .frame(width: 50, height: 50)
                            .background(RoundedRectangle(cornerRadius: Theme.Radius.tile).fill(Theme.tangerine))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Card title").popText(.cardTitle)
                            Text("3 credits · avg 72%").popText(.caption)
                        }
                        Spacer()
                        PopGradeBadge(grade: .cb, fill: Theme.tangerine)
                    }
                    .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
                }

                HStack {
                    ForEach(0..<3) { i in
                        Button { chip = i } label: {
                            PopChip(title: ["Midterm", "Quiz", "Lab"][i], isSelected: chip == i)
                        }
                        .buttonStyle(.plain)
                    }
                    PopStatusPill(status: .studying)
                }

                HStack(spacing: 8) {
                    ForEach(Array(Theme.courseAccents.enumerated()), id: \.offset) { i, _ in
                        PopGradeBadge(grade: .aa, fill: Theme.courseAccent(i), foreground: Theme.onAccent(i))
                    }
                    PopAvatar(profile: nil)
                }

                HStack(spacing: 20) {
                    Button("Save grade") {}.buttonStyle(.popPill)
                    PopFAB {}
                }

                PopTabBar(selection: $tab)
            }
            .padding(20)
        }
        .background(Theme.paper.ignoresSafeArea())
    }
}

#Preview { PopGallery() }
#endif
