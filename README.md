# Tossel - College Tracker

An iOS app for tracking courses, graded items and GPA on your own letter-grade scale.

## Screenshots

<p>
  <img src="docs/screenshots/01-home.png" width="180" alt="Home">
  <img src="docs/screenshots/02-course.png" width="180" alt="Course">
  <img src="docs/screenshots/03-semesters.png" width="180" alt="Semesters">
  <img src="docs/screenshots/06-calendar.png" width="180" alt="Calendar">
</p>

More in [docs/screenshots](docs/screenshots): semester page, grade scale editor, assistant.
All screenshots use fictional sample data.

## Features

- Semesters, courses and graded items (final, midterm, quiz, homework, lab or a custom name).
- Two scoring modes: weighted (average times weight) or direct sum (points added as they are).
- Grading rules: best N of M, a weight per entry, a minimum score, bonus items.
- Configurable grade scale. Presets for A-F, A+ to F (4.0 or 4.3) and AA-FF, or edit letters and points.
- Credit-weighted semester and cumulative GPA. Letters that are not on the scale are kept but left out of the GPA.
- "What do I need on the final?" calculator with a target average per course.
- Calendar of upcoming items in list or month view, and optional exam reminders as local notifications.
- Study status per item: not started, studying, submitted, done.
- Syllabus import from a PDF or screenshots. Weights and dates are filled in for review, and nothing is saved until you confirm.
- Chat assistant for data entry, for example "85 on midterm 2 of BIO220". It proposes changes with undo, and nothing is saved until you apply them.
- Grade reveal screen with confetti and haptics, which can be turned off.

## Tech stack

- Swift 5 language mode, SwiftUI, SwiftData.
- PDFKit and Vision for reading syllabi.
- Foundation Models (Apple Intelligence) for the assistant and syllabus parsing, with a rule-based fallback.
- UserNotifications for exam reminders.
- XCTest for unit tests.
- No third-party dependencies.

## Architecture

The data model is a tree: `Semester` has `Course`s, a course has `GradeElement`s, and an element has dated `GradeEntry` items.
Grade and GPA calculations are plain computed properties in extensions, so the stored models stay small and easy to migrate.
New stored properties are optional or have defaults, which keeps existing stores readable.

| Area | Files |
| --- | --- |
| Models and logic | `Models.swift`, `GradeLogic.swift`, `GradeScale.swift`, `FinalCalculator.swift` |
| Screens | `RootView`, `CourseDetailView`, `CalendarView`, `SemestersView`, `SettingsView`, `OnboardingView` and related views |
| Design system | `Theme.swift` (tokens and the font switch), `PopComponents.swift`, `PopForm.swift` |
| Syllabus import | `SyllabusReader` (PDFKit, Vision), `SyllabusAI`, `SyllabusImport`, `SyllabusImportView` |
| Assistant | `AssistantEngine`, `AssistantAI`, `AssistantAttachments`, `AssistantSchedule`, `AssistantScreenshotUpdate`, `AssistantView` |
| Debug tools | `DebugDemoStore`, `PopGallery`, `MockDataSeeder` |

The assistant first tries a fast rule-based reader for simple messages. Anything else goes to the on-device language model, with a 20 second timeout.
Both paths produce a list of planned changes that the user reviews before anything is written.

## Getting started

Requirements:

- A Mac with Xcode. The project has been built with Xcode 27.2.
- iOS 17 or later as the deployment target. Apple Intelligence features need iOS 26 or later on supported hardware; other devices use the fallback reader.

Build and run:

1. Open `Tossel/Tossel.xcodeproj` in Xcode.
2. Select the `Tossel` scheme and an iPhone simulator.
3. Press Run. For a device, set your own team under Signing & Capabilities and change the bundle identifier if needed.

From the command line:

```bash
xcodebuild -project Tossel/Tossel.xcodeproj -scheme Tossel \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

Tests:

```bash
xcodebuild -project Tossel/Tossel.xcodeproj -scheme Tossel \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Debug launch arguments (debug builds only):

| Argument | Effect |
| --- | --- |
| `-demoStore YES` | In-memory sample data with a current semester. Never touches the real store. |
| `-demoStore empty` | An empty current semester. |
| `-popGallery YES` | A page showing every design component. |
| `-skipSplash YES` | Skips the opening animation. |
| `-hasCompletedOnboarding NO` | Shows onboarding without clearing data. |

## Project structure

```
Tossel/
  Tossel.xcodeproj
  Tossel/            App sources, assets, privacy manifest
  TosselTests/       Unit tests for grade logic, GPA and grade scales
docs/
  design/            Design system notes, icon sources, splash reference
  screenshots/       Screenshots used in this README
```

## Privacy and data handling

All data stays on the device in a local SwiftData store. There is no account, backend, analytics or advertising.
Syllabus import and the assistant run on the device with Apple frameworks, and no documents or messages are uploaded.
The app declares no tracking and no collected data types in its privacy manifest.
The full policy is in the [tossel-privacy](https://github.com/emreburakunlu/tossel-privacy) repository and is published at https://emreburakunlu.github.io/tossel-privacy/.

## Status and roadmap

Status: working app, in development. It is not published on the App Store.

Known limits:

- Light mode only. A dark palette is not designed yet.
- iPhone only.
- The on-device model does not run in the simulator on every host setup, so the simulator shows the fallback reader.

Ideas:

- Dark mode.
- Export and backup of courses and grades.
- More unit tests for the assistant and syllabus parsing.

## Contact

Emre Burak Ünlü - [github.com/emreburakunlu](https://github.com/emreburakunlu)
