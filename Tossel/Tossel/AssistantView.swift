//
//  AssistantView.swift
//  Tossel
//
//  The assistant chat: type what happened ("I got 85 on midterm 2 of
//  CENG213", "CENG216 counts the best 3 of 4 quizzes") and it proposes the
//  exact changes. Nothing is entered until Apply, and Undo stays available.
//  The paperclip imports a syllabus; new courses open in the course form.
//
//  It only enters data — it doesn't answer questions or give advice.
//

import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

private struct ChatMessage: Identifiable {
    enum Role { case user, assistant }
    enum State { case none, pending, applied, cancelled, undone }

    let id = UUID()
    var role: Role
    var text: String
    var attachments: [AssistantAttachment] = []
    var plan: AssistantPlan? = nil
    var state: State = .none
}

struct AssistantView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Semester.order) private var semesters: [Semester]

    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var thinking = false
    @State private var undo: [UUID: [() -> Void]] = [:]
    @State private var reviewing: ReviewItem?
    @State private var showingImport = false
    @State private var attachments: [AssistantAttachment] = []
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showingPhotos = false
    @State private var showingFiles = false
    @State private var clipboardHasContent = false
    @FocusState private var inputFocused: Bool
    @Environment(\.scenePhase) private var scenePhase

    private var activeSemester: Semester? {
        semesters.first(where: { $0.isActive == true }) ?? semesters.last
    }

    private let examples = [
        "I got 85 on midterm 2 of CENG213",
        "CENG216 counts the best 3 of 4 quizzes",
        "Add a term project worth 20% to CENG218",
    ]

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        intro
                        ForEach($messages) { $message in
                            bubble($message).id(message.id)
                        }
                        if thinking {
                            HStack(spacing: 10) {
                                ProgressView().tint(Theme.grape)
                                Text("Working it out…").popText(.caption)
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.white))
                            .id("thinking")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: messages.count) { _, _ in
                    withAnimation { proxy.scrollTo(messages.last?.id, anchor: .bottom) }
                }
                .onChange(of: thinking) { _, now in
                    if now { withAnimation { proxy.scrollTo("thinking", anchor: .bottom) } }
                }
            }
            .background(Theme.paper.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) { inputBar }
            .toolbar(.hidden, for: .navigationBar)
            .popKeyboardDone()
            .safeAreaInset(edge: .top, spacing: 0) {
                PopSheetBar(title: "Assistant", leadingTitle: "Close", leadingAction: { dismiss() })
            }
            .sheet(item: $reviewing) { item in
                CourseFormView(semester: activeSemester, importDraft: item.draft)
            }
            .sheet(isPresented: $showingImport) {
                if let activeSemester { SyllabusImportView(semester: activeSemester) }
            }
            .photosPicker(isPresented: $showingPhotos, selection: $photoItems, maxSelectionCount: 6, matching: .images)
            .fileImporter(isPresented: $showingFiles, allowedContentTypes: [.pdf, .image],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    attachments += urls.compactMap { AssistantAttachment.file(at: $0) }
                }
            }
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                Task {
                    for item in items { if let a = await AssistantAttachment.photo(item) { attachments.append(a) } }
                    photoItems = []
                }
            }
            .onAppear(perform: refreshClipboard)
            .onChange(of: scenePhase) { _, phase in if phase == .active { refreshClipboard() } }
        }
        .tint(Theme.grape)
    }

    // MARK: - Intro

    private var intro: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Tell me what to enter").popText(.cardTitle)
            Text("Scores, letter grades, dates, new elements, weights and grading rules — or a whole new course. I show you every change before it's saved.")
                .font(PopTextStyle.meta.font)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(examples, id: \.self) { example in
                Button { input = example; inputFocused = true } label: {
                    Text(example)
                        .font(PopFont.make(size: 13.5, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Theme.chip))
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            if !AssistantAI.isAvailable {
                Label("Without Apple Intelligence I understand simple messages like the first one. Use Edit course for the rest.",
                      systemImage: "info.circle")
                    .font(PopTextStyle.caption.font)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.lemonTint))
    }

    // MARK: - Bubbles

    @ViewBuilder
    private func bubble(_ message: Binding<ChatMessage>) -> some View {
        let m = message.wrappedValue
        switch m.role {
        case .user:
            HStack {
                Spacer(minLength: 48)
                VStack(alignment: .trailing, spacing: 8) {
                    if !m.attachments.isEmpty { AttachmentStrip(attachments: m.attachments) }
                    if !m.text.isEmpty {
                        Text(m.text)
                            .font(PopFont.make(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.ink))
                    }
                }
            }
        case .assistant:
            VStack(alignment: .leading, spacing: 10) {
                if !m.text.isEmpty {
                    Text(m.text)
                        .font(PopFont.make(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let plan = m.plan {
                    planView(plan, message: message)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.white))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
        }
    }

    @ViewBuilder
    private func planView(_ plan: AssistantPlan, message: Binding<ChatMessage>) -> some View {
        let state = message.wrappedValue.state
        ForEach(plan.changes) { change in
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: state == .applied ? "checkmark.circle.fill" : change.icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(state == .applied ? Theme.mint : Theme.ink)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Theme.chip))
                VStack(alignment: .leading, spacing: 1) {
                    Text(change.title).font(PopFont.make(size: 14, weight: .heavy)).foregroundStyle(Theme.ink)
                    Text(change.detail).popText(.caption)
                }
            }
            .opacity(state == .cancelled || state == .undone ? 0.45 : 1)
            .accessibilityElement(children: .combine)
        }
        ForEach(plan.problems, id: \.self) { problem in
            Label(problem, systemImage: "questionmark.circle")
                .font(PopTextStyle.meta.font)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let draft = plan.newCourse {
            Button("Review \(draft.code.isEmpty ? "the new course" : draft.code)") { reviewing = ReviewItem(draft: draft) }
                .buttonStyle(.popPill)
                .padding(.top, 2)
        }
        if !plan.changes.isEmpty {
            switch state {
            case .pending:
                HStack(spacing: 14) {
                    Button(plan.changes.count == 1 ? "Apply" : "Apply \(plan.changes.count) changes") {
                        apply(message)
                    }
                    .buttonStyle(.popPill)
                    Button("Cancel") { message.wrappedValue.state = .cancelled }
                        .font(PopFont.make(size: 15, weight: .heavy))
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: 44)
                }
                .padding(.top, 2)
            case .applied:
                HStack {
                    Label("Entered", systemImage: "checkmark").font(PopFont.make(size: 14, weight: .heavy)).foregroundStyle(Theme.mint)
                    Spacer()
                    Button("Undo") { undoChanges(message) }
                        .font(PopFont.make(size: 14, weight: .heavy))
                        .foregroundStyle(Theme.grape)
                        .frame(minHeight: 44)
                }
            case .cancelled:
                Text("Cancelled — nothing was changed.").popText(.caption)
            case .undone:
                Text("Undone.").popText(.caption)
            case .none:
                EmptyView()
            }
        }
    }

    // MARK: - Input

    private var canSend: Bool {
        !thinking && (!input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !attachments.isEmpty)
    }

    private var inputBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            if clipboardHasContent {
                PasteButton(supportedContentTypes: [.image, .pdf]) { providers in
                    Task { attachments += await AssistantAttachment.fromProviders(providers) }
                }
                .labelStyle(.titleAndIcon)
                .buttonBorderShape(.capsule)
                .tint(Theme.lemon)
                .foregroundStyle(Theme.ink)
                .frame(minHeight: 44)
            }
            if !attachments.isEmpty {
                AttachmentStrip(attachments: attachments) { item in attachments.removeAll { $0.id == item.id } }
            }
            HStack(alignment: .bottom, spacing: 10) {
                Menu {
                    Button { showingPhotos = true } label: { Label("Photos", systemImage: "photo.on.rectangle") }
                    Button { showingFiles = true } label: { Label("Files", systemImage: "folder") }
                    if activeSemester != nil {
                        Button { showingImport = true } label: { Label("Import a whole syllabus", systemImage: "doc.richtext") }
                    }
                } label: {
                    Image(systemName: "paperclip")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.chip))
                }
                .accessibilityLabel("Add a screenshot or file")

                TextField(attachments.isEmpty ? "Tell me what to enter…" : "Add a note (optional)…",
                          text: $input, axis: .vertical)
                    .lineLimit(1...4)
                    .font(PopFont.make(size: 16, weight: .semibold))
                    .focused($inputFocused)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit(send)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.white))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Theme.ink, lineWidth: Theme.Border.card))

                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Theme.tangerine))
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .opacity(canSend ? 1 : 0.5)
                .accessibilityLabel("Send")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.paper.ignoresSafeArea(edges: .bottom))
    }

    private func refreshClipboard() {
        let board = UIPasteboard.general
        clipboardHasContent = board.hasImages || board.hasURLs
    }

    // MARK: - Actions

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canSend else { return }
        let sent = attachments
        input = ""
        attachments = []
        messages.append(ChatMessage(role: .user, text: text, attachments: sent))
        thinking = true
        if !sent.isEmpty {
            Task { await readAttachments(sent, note: text) }
            return
        }

        let courses = semesters.flatMap(\.sortedCourses)
        let active = activeSemester
        Task {
            var reply: String? = nil
            var commands = AssistantQuickReader.read(text)
            if commands == nil {
                let ctx = AssistantAI.context(for: text, courses: courses, active: active)
                if let r = await AssistantAI.read(text, context: ctx) {
                    commands = r.commands
                    reply = r.message
                } else {
                    commands = []
                    reply = AssistantAI.isAvailable
                        ? "I couldn't work that one out. Try one change at a time, with the course code — e.g. “82 on quiz 5 of PHYS122”."
                        : "On this iPhone I understand simple messages like “85 on midterm 2 of CENG213”, “BA in CENG218” or “CENG212 final is on 14 January”. Use Edit course for anything else."
                }
            }
            let plan = AssistantResolver.plan(commands ?? [], courses: courses, activeSemester: active,
                                              context: context, message: text)
            var response = ChatMessage(role: .assistant, text: reply ?? "", plan: plan)
            if !plan.changes.isEmpty {
                response.state = .pending
                if reply == nil { response.text = plan.changes.count == 1 ? "Here's the change:" : "Here are the changes:" }
            } else if let draft = plan.newCourse {
                response.text = "Here's \(draft.code.isEmpty ? "the new course" : draft.code) — check it and save\(active.map { " to \($0.name)" } ?? "")."
            } else if plan.problems.isEmpty && (reply ?? "").isEmpty {
                response.text = AssistantAI.helpText
            }
            if plan.newCourse != nil && active == nil {
                response.plan?.newCourse = nil
                response.plan?.problems.append("Add a semester first, then I can add the course to it.")
            }
            messages.append(response)
            thinking = false
        }
    }

    /// Reads what was attached and proposes the changes it implies.
    private func readAttachments(_ items: [AssistantAttachment], note: String) async {
        var pages: [String] = []
        for item in items { pages += (try? await item.pages()) ?? [] }
        let active = activeSemester
        let result = await AssistantScreenshotUpdate.outcome(
            pages: pages, note: note, courses: semesters.flatMap(\.sortedCourses), active: active, context: context)
        var response = ChatMessage(role: .assistant, text: result.reply, plan: result.plan)
        if !result.plan.changes.isEmpty { response.state = .pending }
        if result.plan.newCourse != nil && active == nil {
            response.plan?.newCourse = nil
            response.plan?.problems.append("Add a semester first, then I can add the course to it.")
        }
        messages.append(response)
        thinking = false
    }

    private func apply(_ message: Binding<ChatMessage>) {
        guard let plan = message.wrappedValue.plan, message.wrappedValue.state == .pending else { return }
        undo[message.wrappedValue.id] = plan.changes.map { $0.apply() }
        try? context.save()
        message.wrappedValue.state = .applied
        Haptics.success()
        let summary = plan.changes.map { "• \($0.title) — \($0.detail)" }.joined(separator: "\n")
        messages.append(ChatMessage(role: .assistant, text: "Changed this:\n\(summary)"))
    }

    private func undoChanges(_ message: Binding<ChatMessage>) {
        guard let steps = undo[message.wrappedValue.id] else { return }
        steps.reversed().forEach { $0() }
        try? context.save()
        undo[message.wrappedValue.id] = nil
        message.wrappedValue.state = .undone
    }
}

/// `sheet(item:)` needs Identifiable.
private struct ReviewItem: Identifiable {
    let id = UUID()
    let draft: SyllabusImport.CourseDraft
}
