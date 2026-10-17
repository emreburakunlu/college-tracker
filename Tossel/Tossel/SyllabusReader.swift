//
//  SyllabusReader.swift
//  Tossel
//
//  Gets plain text out of a syllabus, entirely on the device:
//    • PDFs: the text layer via PDFKit; pages without one (scans) are
//      rendered and read with Vision text recognition.
//    • Screenshots and photos: Vision text recognition (English and Turkish).
//
//  `relevantText` then trims a long deck down to the pages that talk about
//  the course and its grading, so the on-device model gets a short prompt.
//

import Foundation
import PDFKit
import Vision
import CoreGraphics
import ImageIO

enum SyllabusReader {

    enum ReadError: LocalizedError {
        case unreadableFile
        case noText

        var errorDescription: String? {
            switch self {
            case .unreadableFile: return "That file couldn't be opened."
            case .noText: return "No text could be read from it. Try a clearer screenshot or the PDF itself."
            }
        }
    }

    /// One string per page or image.
    static func pages(fromPDF url: URL) async throws -> [String] {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let doc = PDFDocument(url: url) else { throw ReadError.unreadableFile }
        return try await pages(from: doc)
    }

    static func pages(fromPDFData data: Data) async throws -> [String] {
        guard let doc = PDFDocument(data: data) else { throw ReadError.unreadableFile }
        return try await pages(from: doc)
    }

    private static func pages(from doc: PDFDocument) async throws -> [String] {
        var result: [String] = []
        // Long documents: the grading section is never on page 60.
        for i in 0..<min(doc.pageCount, 40) {
            guard let page = doc.page(at: i) else { continue }
            let text = clean(page.string ?? "")
            if text.count >= 20 {
                result.append(text)
            } else if let image = render(page) {
                result.append(clean(try await recognize(image)))
            }
        }
        guard result.contains(where: { !$0.isEmpty }) else { throw ReadError.noText }
        return result
    }

    static func pages(fromImages images: [Data]) async throws -> [String] {
        var result: [String] = []
        for data in images {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            result.append(clean(try await recognize(image)))
        }
        guard result.contains(where: { !$0.isEmpty }) else { throw ReadError.noText }
        return result
    }

    /// Like `pages(fromImages:)`, but text that sits on the same line across columns (a table
    /// row: date · room · milestone) is joined with " | " instead of coming out column by column.
    static func rowPages(fromImages images: [Data]) async throws -> [String] {
        var result: [String] = []
        for data in images {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            result.append(clean(try await recognizeRows(image)))
        }
        guard result.contains(where: { !$0.isEmpty }) else { throw ReadError.noText }
        return result
    }

    private static func recognizeRows(_ image: CGImage) async throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["en-US", "tr-TR"]
        try VNImageRequestHandler(cgImage: image).perform([request])
        let items = (request.results ?? []).compactMap { o -> (text: String, box: CGRect)? in
            guard let text = o.topCandidates(1).first?.string else { return nil }
            return (text, o.boundingBox)
        }
        // Top to bottom (Vision's origin is bottom-left), then group what shares a line.
        var rows: [[(text: String, box: CGRect)]] = []
        for item in items.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let last = rows.last?.first,
               abs(last.box.midY - item.box.midY) < 0.6 * min(last.box.height, item.box.height) {
                rows[rows.count - 1].append(item)
            } else {
                rows.append([item])
            }
        }
        return rows
            .map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: " | ") }
            .joined(separator: "\n")
    }

    // MARK: - Relevant text

    private static let gradingWords = [
        "%", "grading", "grade", "evaluation", "assessment", "weight", "midterm", "final", "exam",
        "quiz", "homework", "assignment", "lab", "project", "presentation", "take-home", "credit",
        "değerlendirme", "not", "vize", "sınav", "ödev", "proje", "kredi", "ects", "akts",
    ]

    /// The first two pages (title, instructor) plus the pages that look most
    /// like grading or dates, in their original order, up to `limit` characters.
    /// Footer lines repeated on most pages ("Prof. X | CENG 463 … 4/17") are removed.
    static func relevantText(_ pages: [String], limit: Int = 6_000) -> String {
        let pages = removingRepeatedLines(pages)
        guard pages.joined().count > limit else { return pages.joined(separator: "\n\n") }

        func score(_ text: String) -> Int {
            let t = text.lowercased()
            var s = gradingWords.reduce(0) { $0 + (t.contains($1) ? 2 : 0) }
            s += t.filter { $0 == "%" }.count * 3
            s += SyllabusImport.datesIn(text).count
            return s
        }

        var chosen = Set([0, 1].filter { $0 < pages.count })
        var used = chosen.reduce(0) { $0 + pages[$1].count }
        let ranked = pages.indices.filter { !chosen.contains($0) }
            .map { ($0, score(pages[$0])) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
        for (index, _) in ranked where used + pages[index].count <= limit {
            chosen.insert(index)
            used += pages[index].count
        }
        return chosen.sorted().map { pages[$0] }.joined(separator: "\n\n")
    }

    private static func removingRepeatedLines(_ pages: [String]) -> [String] {
        guard pages.count >= 4 else { return pages }
        // Compare with digits blanked so "3/17" and "4/17" count as the same line.
        func key(_ line: String) -> String { String(line.map { $0.isNumber ? "#" : $0 }) }
        var counts: [String: Int] = [:]
        for page in pages {
            for k in Set(page.components(separatedBy: .newlines).map(key)) where k.count > 15 {
                counts[k, default: 0] += 1
            }
        }
        let repeated = Set(counts.filter { $0.value * 2 > pages.count }.keys)
        return pages.map { page in
            page.components(separatedBy: .newlines).filter { !repeated.contains(key($0)) }.joined(separator: "\n")
        }
    }

    // MARK: - Helpers

    /// Drops the object-replacement characters PDFKit leaves for images, and blank lines.
    private static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{FFFC}", with: "")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private static func render(_ page: PDFPage) -> CGImage? {
        let bounds = page.bounds(for: .mediaBox)
        let scale = 2000 / max(bounds.width, bounds.height, 1)
        let width = Int(bounds.width * scale), height = Int(bounds.height * scale)
        guard width > 0, height > 0,
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.scaleBy(x: scale, y: scale)
        page.draw(with: .mediaBox, to: ctx)
        return ctx.makeImage()
    }

    /// Synchronous and slow (~1 s per page) — callers run the reader off the main thread.
    private static func recognize(_ image: CGImage) async throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["en-US", "tr-TR"]
        try VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }
}
