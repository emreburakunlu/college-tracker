# College Tracker — "Pop" redesign spec

Status: implemented in SwiftUI on branch `pop-redesign` (all screens and the six new features).
Chosen direction: **A · Pop** (playful, chunky, colorful). Directions B (Glass) and C (Score)
are kept in `screens/` as archived alternatives — do not build them.

Source sketches: `docs/design/screens/*.dc.html`. Each file is one 390×844 screen written with
inline styles, so the exact values (sizes, colors, radii, padding) can be read straight from the
markup. They are not runnable without the Design canvas runtime; treat them as a spec.

## Rules for the redesign

- Replace the interface only. Do NOT change `Models.swift`, `GradeLogic.swift`, `UserProfile.swift`
  or the scoring behavior (weighted and direct-sum modes, İztech 4.0 scale, S = pass/fail).
- Keep every existing function. Add only what is listed under "New in the redesign".
- Light mode only for now (dark mode is not designed yet).
- Minimum touch target 44 pt. Text contrast 4.5:1.

## Design tokens

Colors
| name | hex | use |
| --- | --- | --- |
| ink | #1A1530 | text, borders, tab bar, hard shadows |
| paper | #FAF8F5 | screen background |
| white | #FFFFFF | cards |
| muted | #5B5470 | secondary text |
| chip | #F0EDF6 | unselected chips and keypad keys |
| hairline | #D9D4E4 | unselected card borders, sheet handle |
| grape | #7B4DFF | cumulative GPA card, Midterm icon, grade-reveal background |
| mint | #27C28A | term GPA card, positive states, toggles on |
| tangerine | #FF7A2F | primary action buttons, FAB |
| lemon | #FFD23F | highlights, active tab pill, upcoming card, avatar |
| lilac | #B9A3FF | third course accent, Homework icon |
| lemon-tint | #FFF3C2 | "current semester" card fill |
| danger | #C2281E | destructive actions only |

Course accents cycle: tangerine, mint, lilac, lemon, grape. A course's grade badge uses its accent.

Type — family **Bricolage Grotesque** (weights 600 and 800). Add the font files to the app bundle
and list them under UIAppFonts; if that is not wanted, fall back to SF Pro Rounded heavy.
| style | size / weight |
| --- | --- |
| screen title | 34 / 800, tracking -0.02em |
| hero numeral | 54–58 / 800, tracking -0.03em |
| section title | 20 / 800 |
| card title | 16–18 / 800 |
| body / meta | 13–15 / 600 |
| caption | 12–13 / 600, color muted |

Shape
- Hero cards radius 28, list cards radius 22, tiles radius 15, chips radius 14–16, pills fully round.
- Cards on paper use a 2 pt ink border; colored hero cards have no border.
- Primary buttons: 2.5 pt ink border, tangerine fill, hard offset shadow 4 pt right / 4 pt down in ink, no blur.
- Hero cards are tilted: cumulative -1.5°, term +1.2°, course header -1°.
- Tab bar: floating ink pill, 64 pt high, 20 pt side inset, 26 pt above the bottom. The active tab becomes a lemon pill with icon + label; the other tabs are icon-only (white).
- Quick-add "+" is a 58 pt tangerine circle with the hard shadow, above the tab bar on Home.
- Icons: 2.2–2.4 pt rounded strokes (SF Symbols are fine if they match that weight).

## Screen map (sketch → SwiftUI)

| sketch | replaces / creates | notes |
| --- | --- | --- |
| `Main.dc.html` Home | `RootView.swift`, `MainTabView.swift` | greeting, two GPA cards, "Coming up", course list, FAB |
| `PopCourse.dc.html` | `CourseDetailView.swift` | header card, two stat cards, final-calculator, element rows |
| `PopCalendar.dc.html` | `CalendarView.swift` | week strip + agenda grouped by day; keep the `UpcomingFeed` logic |
| `PopSemesters.dc.html` | `SemestersView.swift`, `SemesterDetailView.swift` | cumulative hero, semester cards, current-semester prompt |
| `PopSettings.dc.html` | `SettingsView.swift`, `ProfileView.swift` | profile card, look & feel, reminders, data actions |
| `PopAddSheet.dc.html` | new `QuickAddSheet.swift`; supersedes `EntryFormView` / `AssessmentFormView` | course chips, element picker, keypad |
| `PopWelcome.dc.html`, `PopProfile.dc.html` | `OnboardingView.swift` | intro page + profile step; keep the sample-data / fresh-start choice |
| `PopReveal.dc.html` | new `GradeRevealView.swift` | shown after a letter grade is saved |

## New in the redesign (not in the current app)

1. **"What do I need on the final?"** calculator on the course screen.
   `needed = (target − earned) / (remainingWeight / 100)` where `earned = Σ elementAverage × weight / 100`
   over graded elements and `remainingWeight` is the weight of elements with no graded entry.
   Sample: earned 43.8, remaining 40, target 70 → 65.5. Weighted courses only; hide it for direct-sum courses.
   The "Average so far" card is the existing `currentAverage`; "If final = 0" is the existing `projectedGrade`.
2. **Quick-add sheet** with a number keypad (score out of 100) — the fastest path to log a grade.
3. **Grade reveal** screen with confetti and haptics, with an on/off toggle in Settings ("Confetti & haptics").
4. **Reminders** setting ("Remind me before exams", 1 day before) using local notifications.
5. **Current-semester prompt** on the Semesters screen when the newest semester has no courses.
6. **Calendar week strip** instead of a flat list.

## Placeholder content in the sketches (replace with real data)

- "Coming up" items, calendar entries, and the course scores 74 / 80 / 70 / 66 are invented.
- Semester GPAs other than Spring 2025/26 (3.25) are placeholders.
- The "5 day streak" chip belongs to direction C and is not part of Pop.

## Suggested build order

1. `Theme.swift`: tokens above, font, shared components (card, chip, pill button, hard-shadow modifier, tab bar).
2. Home + tab bar. 3. Course detail + calculator. 4. Quick-add sheet. 5. Calendar. 6. Semesters.
7. Settings. 8. Onboarding. 9. Grade reveal. After each step build and run in the simulator and compare with the sketch.
