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
