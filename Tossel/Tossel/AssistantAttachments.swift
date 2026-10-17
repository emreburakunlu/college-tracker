//
//  AssistantAttachments.swift
//  Tossel
//
//  Screenshots and files you add to the assistant chat: pasted from the
//  clipboard, picked from Photos, or chosen in Files. Held in memory until
//  sent; nothing is stored.
//

import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

struct AssistantAttachment: Identifiable {
    enum Kind { case image, pdf }

    let id = UUID()
    var kind: Kind
    var data: Data
    var name: String
    var thumbnail: UIImage?

    /// Text pages for the reader (Vision for images, PDFKit for PDFs).
    func pages() async throws -> [String] {
        switch kind {
        case .image: return try await SyllabusReader.pages(fromImages: [data])
        case .pdf:   return try await SyllabusReader.pages(fromPDFData: data)
        }
    }

    /// Text with table rows kept together (for calendar screenshots); same as `pages()` for PDFs.
    func rowPages() async throws -> [String] {
        switch kind {
        case .image: return try await SyllabusReader.rowPages(fromImages: [data])
        case .pdf:   return try await SyllabusReader.pages(fromPDFData: data)
        }
    }

    static func image(_ image: UIImage, name: String = "Screenshot") -> AssistantAttachment? {
        guard let data = image.jpegData(compressionQuality: 0.9) else { return nil }
        return AssistantAttachment(kind: .image, data: data, name: name, thumbnail: image.thumbnail(maxSide: 160))
    }

    static func file(at url: URL) -> AssistantAttachment? {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)
        if type?.conforms(to: .pdf) ?? (url.pathExtension.lowercased() == "pdf") {
            return AssistantAttachment(kind: .pdf, data: data, name: url.lastPathComponent, thumbnail: nil)
        }
        guard let image = UIImage(data: data) else { return nil }
        return AssistantAttachment(kind: .image, data: data, name: url.lastPathComponent,
                                   thumbnail: image.thumbnail(maxSide: 160))
    }

    static func photo(_ item: PhotosPickerItem) async -> AssistantAttachment? {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return nil }
        return AssistantAttachment(kind: .image, data: data, name: "Screenshot", thumbnail: image.thumbnail(maxSide: 160))
    }

    /// What the system PasteButton hands over (no permission prompt): images or a PDF.
    static func fromProviders(_ providers: [NSItemProvider]) async -> [AssistantAttachment] {
        var result: [AssistantAttachment] = []
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier),
               let data = await provider.loadData(UTType.pdf) {
                result.append(AssistantAttachment(kind: .pdf, data: data, name: "Pasted PDF", thumbnail: nil))
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
                      let data = await provider.loadData(UTType.image), let ui = UIImage(data: data),
                      let item = image(ui, name: "Pasted screenshot") {
                result.append(item)
            }
        }
        return result
    }
}

private extension NSItemProvider {
    func loadData(_ type: UTType) async -> Data? {
        await withCheckedContinuation { continuation in
            loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in continuation.resume(returning: data) }
        }
    }
}

private extension UIImage {
    func thumbnail(maxSide: CGFloat) -> UIImage {
        let scale = min(maxSide / max(size.width, size.height), 1)
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return UIGraphicsImageRenderer(size: target).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}

// MARK: - Views

/// Thumbnails of what is attached; `onRemove` nil = read-only (inside a sent bubble).
struct AttachmentStrip: View {
    let attachments: [AssistantAttachment]
    var onRemove: ((AssistantAttachment) -> Void)? = nil

    var body: some View {
        if onRemove == nil {
            row   // inside a sent bubble: a few small thumbnails, right-aligned by the bubble
        } else {
            ScrollView(.horizontal, showsIndicators: false) { row }
        }
    }

    private var row: some View {
        HStack(spacing: 8) {
            ForEach(attachments) { item in
                    ZStack(alignment: .topTrailing) {
                        thumb(item)
                            .padding([.top, .trailing], onRemove == nil ? 0 : 8)
                        if let onRemove {
                            Button { onRemove(item) } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundStyle(Theme.white)
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(Theme.ink))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .offset(x: 11, y: -11)
                            .accessibilityLabel("Remove \(item.name)")
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private func thumb(_ item: AssistantAttachment) -> some View {
        Group {
            if let image = item.thumbnail {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "doc.richtext").font(.system(size: 22, weight: .bold))
                    Text(item.name).font(PopFont.make(size: 10, weight: .heavy)).lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(Theme.ink)
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.lemon)
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
    }
}

// MARK: - Text field that accepts pasted screenshots

/// A multi-line text field whose long-press menu offers Paste for images and
/// PDFs too (SwiftUI's TextField only pastes text). Pasted files go to
/// `onPasteAttachments`; Return sends.
struct ChatTextView: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String
    @Binding var isFocused: Bool
    var onSubmit: () -> Void
    var onPasteAttachments: ([NSItemProvider]) -> Void

    func makeUIView(context: Context) -> PasteTextView {
        let view = PasteTextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.font = UIFont.systemFont(ofSize: 16, weight: .semibold).rounded()
        view.textColor = UIColor(Theme.ink)
        view.tintColor = UIColor(Theme.grape)
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.autocorrectionType = .no
        view.returnKeyType = .send
        view.isScrollEnabled = false
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.onPasteAttachments = { context.coordinator.parent.onPasteAttachments($0) }

        let label = UILabel()
        label.text = placeholder
        label.font = view.font
        label.textColor = UIColor(Theme.muted).withAlphaComponent(0.55)
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            label.topAnchor.constraint(equalTo: view.topAnchor),
        ])
        context.coordinator.placeholder = label
        return view
    }

    func updateUIView(_ view: PasteTextView, context: Context) {
        context.coordinator.parent = self
        if view.text != text { view.text = text }
        context.coordinator.placeholder?.text = placeholder
        context.coordinator.placeholder?.isHidden = !text.isEmpty
        // Only ever asks for focus; losing it is reported by the delegate, so a stale
        // binding can never close the keyboard while typing.
        if isFocused, !view.isFirstResponder {
            DispatchQueue.main.async { view.becomeFirstResponder() }
        }
    }

    /// One to four lines tall.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: PasteTextView, context: Context) -> CGSize? {
        let width = proposal.width ?? 240
        let line = uiView.font?.lineHeight ?? 20
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let height = min(max(fitted, line), line * 4)
        uiView.isScrollEnabled = fitted > line * 4
        return CGSize(width: width, height: height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ChatTextView
        var placeholder: UILabel?
        init(_ parent: ChatTextView) { self.parent = parent }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            placeholder?.isHidden = !textView.text.isEmpty
        }
        func textViewDidBeginEditing(_ textView: UITextView) { parent.isFocused = true }
        func textViewDidEndEditing(_ textView: UITextView) { parent.isFocused = false }
        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if text == "\n" { parent.onSubmit(); return false }
            return true
        }
    }
}

final class PasteTextView: UITextView {
    var onPasteAttachments: (([NSItemProvider]) -> Void)?

    private var clipboardHasFiles: Bool {
        let board = UIPasteboard.general
        return board.hasImages || board.contains(pasteboardTypes: [UTType.pdf.identifier])
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(paste(_:)), clipboardHasFiles { return true }
        return super.canPerformAction(action, withSender: sender)
    }

    override func paste(_ sender: Any?) {
        if clipboardHasFiles {
            let providers = UIPasteboard.general.itemProviders
            onPasteAttachments?(providers)
            // Any text that came with it is still pasted.
            if UIPasteboard.general.hasStrings { super.paste(sender) }
        } else {
            super.paste(sender)
        }
    }
}

private extension UIFont {
    func rounded() -> UIFont {
        guard let descriptor = fontDescriptor.withDesign(.rounded) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}
