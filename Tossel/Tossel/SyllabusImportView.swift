//
//  SyllabusImportView.swift
//  Tossel
//
//  "Import from a syllabus": pick a PDF or a few screenshots, read them on
//  the device, then review the result in the course form before saving.
//
//  Opened for a semester (adds a course, or updates the one with the same
//  code) or for a course (updates it).
//

import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

struct SyllabusImportView: View {
    @Environment(\.dismiss) private var dismiss
    let semester: Semester
    /// Set when updating a specific course.
    var course: Course? = nil
    /// Set when opened from the assistant chat: the chosen files are handed back
    /// to the chat as attachments (so a note can be added) instead of being imported here.
    var onPick: (([AssistantAttachment]) -> Void)? = nil

    private enum Phase {
        case choosing
        case reading(String)
        /// A course in this semester already has the imported code.
        case matchFound(SyllabusImport.CourseDraft, Course)
        case review(SyllabusImport.CourseDraft, Course?)
        case failed(String)
    }

    @State private var phase: Phase = .choosing
    @State private var showingFileImporter = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var work: Task<Void, Never>?

    private let availability = SyllabusAI.availability

    var body: some View {
        switch phase {
        case .review(let draft, let target):
            // The form has its own Cancel / Save; both close this whole sheet.
            CourseFormView(semester: semester, course: target, importDraft: draft)
        default:
            NavigationStack {
                content
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(Theme.paper.ignoresSafeArea())
                    .toolbar(.hidden, for: .navigationBar)
                    .safeAreaInset(edge: .top, spacing: 0) {
                        PopSheetBar(leadingTitle: "Cancel", leadingAction: { work?.cancel(); dismiss() })
                    }
            }
            .tint(Theme.grape)
            .fileImporter(isPresented: $showingFileImporter,
                          allowedContentTypes: [.pdf, .image],
                          allowsMultipleSelection: false) { result in
                guard case .success(let urls) = result, let url = urls.first else { return }
                if let onPick {
                    if let item = AssistantAttachment.file(at: url) { onPick([item]) }
                    dismiss()
                } else {
                    start(.file(url))
                }
            }
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                if let onPick {
                    Task {
                        var picked: [AssistantAttachment] = []
                        for item in items { if let a = await AssistantAttachment.photo(item) { picked.append(a) } }
                        photoItems = []
                        onPick(picked)
                        dismiss()
                    }
                } else {
                    start(.photos(items))
                }
            }
            .onDisappear { work?.cancel() }
        }
    }

    // MARK: - Screens

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .choosing:
            choosing
        case .reading(let step):
            VStack(spacing: 18) {
                Spacer(minLength: 60)
                ProgressView().controlSize(.large).tint(Theme.grape)
                Text(step).popText(.sectionTitle)
                Text("Usually 5–15 seconds. Everything stays on your iPhone.")
                    .popText(.caption)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        case .matchFound(let draft, let existing):
            VStack(alignment: .leading, spacing: 14) {
                Text("\(existing.displayCode) is already here").popText(.screenTitle)
                Text("Update it with the syllabus — scores you've entered are kept — or add the syllabus as a separate course.")
                    .font(PopTextStyle.body.font).foregroundStyle(Theme.muted)
                Button("Update \(existing.displayCode)") { phase = .review(draft, existing) }
                    .buttonStyle(.popPillWide)
                    .padding(.top, 8)
                Button("Add as a new course") { phase = .review(draft, nil) }
                    .font(PopFont.make(size: 15, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(.top, 24)
        case .failed(let message):
            VStack(alignment: .leading, spacing: 14) {
                Text("Couldn't read that").popText(.screenTitle)
                Text(message).font(PopTextStyle.body.font).foregroundStyle(Theme.muted)
                Button("Try another file") { phase = .choosing }
                    .buttonStyle(.popPillWide)
                    .padding(.top, 8)
            }
            .padding(.top, 24)
        case .review:
            EmptyView()
        }
    }

    private var choosing: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(onPick != nil ? "Add a screenshot or file" : course == nil ? "Import a syllabus" : "Update from syllabus")
                    .popText(.screenTitle)
                Text(onPick != nil ? "It waits in the chat so you can add a note — like which course it's from — before sending."
                     : course.map { "The grading and dates from the syllabus are merged into \($0.displayCode). You check everything before it's saved." }
                     ?? "Pick the syllabus PDF or screenshots of it. The course, its grade weights and any exam dates are filled in for you to check before saving.")
                    .font(PopTextStyle.body.font)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 12)

            Button { showingFileImporter = true } label: {
                optionCard(icon: "doc.richtext", title: "Choose a PDF or image",
                           detail: "From Files — the syllabus or the first-week slides", fill: Theme.lemon)
            }
            .buttonStyle(.plain)

            PhotosPicker(selection: $photoItems, maxSelectionCount: 6, matching: .images) {
                optionCard(icon: "photo.on.rectangle", title: "Choose screenshots",
                           detail: "Up to 6 — include the grading section", fill: Theme.mint)
            }
            .buttonStyle(.plain)

            Label(availability.explanation,
                  systemImage: availability == .available ? "lock.shield" : "info.circle")
                .font(PopTextStyle.meta.font)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
    }

    private func optionCard(icon: String, title: String, detail: String, fill: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous).fill(fill))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).popText(.cardTitle)
                Text(detail).popText(.caption)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(Theme.muted)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous).fill(Theme.white))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
        .contentShape(Rectangle())
    }

    // MARK: - Reading

    private enum Source {
        case file(URL)
        case photos([PhotosPickerItem])
    }

    private func start(_ source: Source) {
        phase = .reading("Reading the file…")
        let existingCourses = semester.sortedCourses
        work = Task {
            do {
                let description: String
                let pages: [String]
                let rowPages: [String]
                switch source {
                case .file(let url):
                    description = url.lastPathComponent
                    let isPDF = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)?
                        .conforms(to: .pdf) ?? (url.pathExtension.lowercased() == "pdf")
                    let read: (pages: [String], rows: [String]) = try await Task.detached {
                        if isPDF {
                            let pages = try await SyllabusReader.pages(fromPDF: url)
                            return (pages, pages)
                        }
                        let accessing = url.startAccessingSecurityScopedResource()
                        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                        let data = try Data(contentsOf: url)
                        return (try await SyllabusReader.pages(fromImages: [data]),
                                try await SyllabusReader.rowPages(fromImages: [data]))
                    }.value
                    pages = read.pages
                    rowPages = read.rows
                case .photos(let items):
                    description = items.count == 1 ? "1 screenshot" : "\(items.count) screenshots"
                    var images: [Data] = []
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self) { images.append(data) }
                    }
                    let read: (pages: [String], rows: [String]) = try await Task.detached {
                        (try await SyllabusReader.pages(fromImages: images), try await SyllabusReader.rowPages(fromImages: images))
                    }.value
                    pages = read.pages
                    rowPages = read.rows
                }
                try Task.checkCancellation()

                phase = .reading("Working out the grading…")
                let draft = await Task.detached {
                    let result = await SyllabusAI.read(pages: pages)
                    var draft = SyllabusImport.draft(from: result.raw, sourceText: result.sourceText,
                                                     sourceDescription: description, readByModel: result.readByModel)
                    if result.modelFailure != nil {
                        draft.notes.insert("Apple Intelligence couldn't read this file, so the simple reader filled in what it could.", at: 0)
                    }
                    // A calendar table: dates for the grading items, or the items themselves.
                    if let note = ScheduleReader.improve(&draft, rows: ScheduleReader.rows(in: rowPages)) {
                        draft.notes.append(note + " Check them.")
                    }
                    return draft
                }.value
                try Task.checkCancellation()
                photoItems = []

                if let course {
                    var draft = draft
                    if !draft.code.isEmpty, draft.code != SyllabusImport.normalizedCode(course.code) {
                        draft.notes.insert("This syllabus is for \(draft.code), not \(course.displayCode). Check you picked the right file before saving.", at: 0)
                    }
                    phase = .review(draft, course)
                } else if !draft.code.isEmpty,
                          let match = existingCourses.first(where: { SyllabusImport.normalizedCode($0.code) == draft.code }) {
                    phase = .matchFound(draft, match)
                } else {
                    phase = .review(draft, nil)
                }
            } catch is CancellationError {
                return
            } catch {
                photoItems = []
                phase = .failed(error.localizedDescription)
            }
        }
    }
}
