# College Tracker

A clean, modern iOS app to track your university courses, tasks (finals, midterms, homework, quizzes, labs…), and compute course grades and GPA on the İztech 4.0 scale.

Built with **SwiftUI + SwiftData** (no external dependencies).

## Features

- **Semesters → Courses → Tasks** hierarchy, like your Notion setup.
- Per course: code, name, credit, instructor, and a manually entered **letter grade** (AA…FF).
- Per task: type, **custom weight %** (e.g. Final 35%, Midterm 20% — different per course), score /100, due date, and study status (**Not Started / Studying / Done**).
- Automatic calculations:
  - **Current average** (weighted over graded tasks)
  - **Projected grade** (assumes ungraded tasks score 0)
  - **Weight checker** (warns if task weights don't add to 100%)
  - **Semester GPA** (credit-weighted)
  - **Cumulative GPA** across all semesters
- All data stored **locally on device** (SwiftData). Nothing leaves your phone.

## How to run it on your iPhone

1. Open **`CollegeTracker.xcodeproj`** in **Xcode 16** (or newer) on your Mac.
2. In the Project navigator, select the **CollegeTracker** project → **Signing & Capabilities** tab.
3. Set **Team** to your personal Apple ID (Xcode → Settings → Accounts → add your Apple ID if needed). If the bundle ID `com.emre.CollegeTracker` is taken, change it to something unique like `com.<yourname>.CollegeTracker`.
4. Plug in your iPhone (or use Wi-Fi). Select it as the run destination at the top.
5. Press **▶︎ Run** (⌘R). First time on a real device: on the iPhone go to **Settings → General → VPN & Device Management** and trust your developer certificate.

> Requires iOS 17.0+ (your iPhone 16 is fine). With a free Apple ID, the app stays installed ~7 days before it needs to be re-run from Xcode; a paid developer account removes that limit.

## Project structure

```
CollegeTracker/
├─ CollegeTrackerApp.swift     App entry + SwiftData container
├─ Models.swift                Semester, Course, AssessmentItem + enums
├─ GradeLogic.swift            GPA / average / weight calculations
├─ Theme.swift                 Colors, GPA ring, badges, chips
├─ RootView.swift              Cumulative GPA + semester list
├─ SemesterDetailView.swift    Semester GPA + course list
├─ CourseDetailView.swift      Course summary + task list
├─ CourseFormView.swift        Add / edit a course
├─ AssessmentFormView.swift    Add / edit a task
└─ SemesterFormView.swift      Add / rename a semester
```
