import CoreGraphics
import CoreText
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

nonisolated enum CollectionExportFormat: String, CaseIterable, Identifiable, Sendable {
    case combinedPDF
    case zipArchive
    case originalFiles

    var id: String { rawValue }
    nonisolated var title: String {
        switch self {
        case .combinedPDF: "Combined PDF"
        case .zipArchive: "ZIP archive"
        case .originalFiles: "Original files"
        }
    }
    var detail: String {
        switch self {
        case .combinedPDF: "Summary, then supported PDFs and images"
        case .zipArchive: "Summary PDF and every selected original file"
        case .originalFiles: "Summary PDF and individual original files"
        }
    }
}

struct CollectionExportDocument: Identifiable, Sendable {
    let id: UUID
    let sourceURL: URL
    let originalFilename: String
    let documentTypeName: String?
    let fileSize: Int64
    let requirementNames: [String]
}

struct CollectionExportRequirement: Identifiable, Sendable {
    let id: UUID
    let name: String
    let isMandatory: Bool
    let state: String
    let matchedDocumentID: UUID?
    let matchedDocumentFilename: String?
}

struct CollectionExportRequest: Sendable {
    let collectionName: String
    let purpose: String
    let generatedAt: Date
    let format: CollectionExportFormat
    let includeImagesAsPDFPages: Bool
    let documents: [CollectionExportDocument]
    let requirements: [CollectionExportRequirement]
}

struct CollectionExportResult: Identifiable, Sendable {
    let id: UUID
    let shareURLs: [URL]
    let cleanupDirectory: URL
}

nonisolated enum CollectionExportError: LocalizedError {
    case noReadableDocuments
    case missingStoredFile(String)
    case unreadablePDF(String)
    case unsupportedImage(String)
    case invalidPDFOutput
    case invalidArchivePath
    case archiveTooLarge
    case couldNotCreateExport

    var errorDescription: String? {
        switch self {
        case .noReadableDocuments: "Doculet couldn’t find any files to export. Try refreshing the collection."
        case .missingStoredFile(let name): "The stored copy of “\(name)” is unavailable. The original was not changed."
        case .unreadablePDF(let name): "“\(name)” couldn’t be opened as a PDF, so the export was stopped."
        case .unsupportedImage(let name): "“\(name)” couldn’t be converted into a PDF page."
        case .invalidPDFOutput: "Doculet couldn’t create the collection PDF. Please try again."
        case .invalidArchivePath: "A filename could not be safely added to the archive."
        case .archiveTooLarge: "The selected files exceed the size supported by this ZIP format. Try exporting fewer files."
        case .couldNotCreateExport: "Doculet couldn’t prepare a temporary export. Check available storage and try again."
        }
    }
}

nonisolated struct CollectionExportService: Sendable {
    func export(
        _ request: CollectionExportRequest,
        progress: @escaping @MainActor @Sendable (String) -> Void = { _ in }
    ) async throws -> CollectionExportResult {
        let task = Task.detached(priority: .userInitiated) {
            try await Self.performExport(request, progress: progress)
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    func cleanup(_ result: CollectionExportResult) {
        try? FileManager.default.removeItem(at: result.cleanupDirectory)
    }

    private static func performExport(
        _ request: CollectionExportRequest,
        progress: @escaping @MainActor @Sendable (String) -> Void
    ) async throws -> CollectionExportResult {
        let fileManager = FileManager.default
        let directory = fileManager.temporaryDirectory.appendingPathComponent("DoculetExport-\(UUID().uuidString)", isDirectory: true)
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try applyExportProtection(to: directory)
            try Task.checkCancellation()
            let summaryURL = directory.appendingPathComponent("Collection Summary.pdf")
            await progress("Preparing collection summary")
            try makeSummaryPDF(request, destination: summaryURL)
            try applyExportProtection(to: summaryURL)

            let shareURLs: [URL]
            switch request.format {
            case .combinedPDF:
                let combined = directory.appendingPathComponent("\(safeCollectionName(request.collectionName)).pdf")
                await progress("Combining selected documents")
                try makeCombinedPDF(request, summaryURL: summaryURL, destination: combined, directory: directory)
                try applyExportProtection(to: combined)
                shareURLs = [combined]
            case .zipArchive:
                let archive = directory.appendingPathComponent("\(safeCollectionName(request.collectionName)).zip")
                await progress("Packing original files")
                var entries: [(URL, String)] = [(summaryURL, "Collection Summary.pdf")]
                var usedNames = Set<String>()
                for document in request.documents {
                    try Task.checkCancellation()
                    guard fileManager.fileExists(atPath: document.sourceURL.path) else {
                        throw CollectionExportError.missingStoredFile(document.originalFilename)
                    }
                    let filename = uniqueFilename(document.originalFilename, used: &usedNames)
                    entries.append((document.sourceURL, "Documents/\(filename)"))
                }
                try StoredZIPArchive.write(entries: entries, to: archive)
                try applyExportProtection(to: archive)
                shareURLs = [archive]
            case .originalFiles:
                await progress("Preparing original files")
                var usedNames: Set<String> = ["collection summary.pdf"]
                var copied: [URL] = []
                for document in request.documents {
                    try Task.checkCancellation()
                    guard fileManager.fileExists(atPath: document.sourceURL.path) else {
                        throw CollectionExportError.missingStoredFile(document.originalFilename)
                    }
                    let filename = uniqueFilename(document.originalFilename, used: &usedNames)
                    let destination = directory.appendingPathComponent(filename)
                    try fileManager.copyItem(at: document.sourceURL, to: destination)
                    try applyExportProtection(to: destination)
                    copied.append(destination)
                }
                shareURLs = [summaryURL] + copied
            }
            try Task.checkCancellation()
            return CollectionExportResult(id: UUID(), shareURLs: shareURLs, cleanupDirectory: directory)
        } catch {
            try? fileManager.removeItem(at: directory)
            throw error
        }
    }

    private static func makeCombinedPDF(
        _ request: CollectionExportRequest,
        summaryURL: URL,
        destination: URL,
        directory: URL
    ) throws {
        guard let output = PDFDocument(url: summaryURL) else { throw CollectionExportError.invalidPDFOutput }
        for (index, document) in request.documents.enumerated() {
            try Task.checkCancellation()
            guard FileManager.default.fileExists(atPath: document.sourceURL.path) else {
                throw CollectionExportError.missingStoredFile(document.originalFilename)
            }
            let pathExtension = document.sourceURL.pathExtension.lowercased()
            if pathExtension == "pdf" {
                guard let source = PDFDocument(url: document.sourceURL) else { throw CollectionExportError.unreadablePDF(document.originalFilename) }
                appendPages(from: source, to: output)
            } else if isImageExtension(pathExtension), request.includeImagesAsPDFPages {
                let convertedURL = directory.appendingPathComponent("converted-\(index).pdf")
                try makeImagePDF(sourceURL: document.sourceURL, destination: convertedURL, displayName: document.originalFilename)
                guard let source = PDFDocument(url: convertedURL) else { throw CollectionExportError.unsupportedImage(document.originalFilename) }
                appendPages(from: source, to: output)
                try? FileManager.default.removeItem(at: convertedURL)
            }
        }
        guard output.write(to: destination) else { throw CollectionExportError.invalidPDFOutput }
    }

    private static func appendPages(from source: PDFDocument, to destination: PDFDocument) {
        for index in 0..<source.pageCount {
            if let page = source.page(at: index) { destination.insert(page, at: destination.pageCount) }
        }
    }

    private static func makeImagePDF(sourceURL: URL, destination: URL, displayName: String) throws {
        guard let imageSource = CGImageSourceCreateWithURL(sourceURL as CFURL, nil) else {
            throw CollectionExportError.unsupportedImage(displayName)
        }
        let imageCount = CGImageSourceGetCount(imageSource)
        guard imageCount > 0 else { throw CollectionExportError.unsupportedImage(displayName) }
        var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let context = CGContext(destination as CFURL, mediaBox: &mediaBox, nil) else {
            throw CollectionExportError.invalidPDFOutput
        }
        let imageOptions: CFDictionary = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4_000
        ] as CFDictionary
        for index in 0..<imageCount {
            try Task.checkCancellation()
            guard let image = CGImageSourceCreateThumbnailAtIndex(imageSource, index, imageOptions) else {
                context.closePDF()
                throw CollectionExportError.unsupportedImage(displayName)
            }
            context.beginPDFPage(nil)
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(mediaBox)
            let margin: CGFloat = 36
            let available = CGRect(x: margin, y: margin, width: mediaBox.width - margin * 2, height: mediaBox.height - margin * 2)
            let scale = min(available.width / CGFloat(image.width), available.height / CGFloat(image.height))
            let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            let imageRect = CGRect(x: (mediaBox.width - size.width) / 2, y: (mediaBox.height - size.height) / 2, width: size.width, height: size.height)
            context.draw(image, in: imageRect)
            context.endPDFPage()
        }
        context.closePDF()
    }

    private static func makeSummaryPDF(_ request: CollectionExportRequest, destination: URL) throws {
        let text = summaryText(request)
        let bodyFont = CTFontCreateWithName("Helvetica" as CFString, 10, nil)
        let boldFont = CTFontCreateWithName("Helvetica-Bold" as CFString, 11, nil)
        let titleFont = CTFontCreateWithName("Helvetica-Bold" as CFString, 23, nil)
        let dark = CGColor(red: 0.13, green: 0.15, blue: 0.13, alpha: 1)
        let green = CGColor(red: 0.20, green: 0.36, blue: 0.27, alpha: 1)
        let attributed = NSMutableAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): bodyFont,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): dark
        ])
        applyFont(titleFont, to: "DOCULET COLLECTION EXPORT", in: attributed, color: green)
        applyFont(boldFont, to: "COLLECTION", in: attributed, color: dark)
        applyFont(boldFont, to: "REQUIREMENT CHECKLIST", in: attributed, color: dark)
        applyFont(boldFont, to: "DOCUMENT INDEX", in: attributed, color: dark)

        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let context = CGContext(destination as CFURL, mediaBox: &mediaBox, nil) else {
            throw CollectionExportError.invalidPDFOutput
        }
        let bodyRect = CGRect(x: 48, y: 46, width: mediaBox.width - 96, height: mediaBox.height - 92)
        var location = 0
        while location < attributed.length {
            try Task.checkCancellation()
            let path = CGPath(rect: bodyRect, transform: nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: location, length: 0), path, nil)
            let visible = CTFrameGetVisibleStringRange(frame)
            guard visible.length > 0 else { context.closePDF(); throw CollectionExportError.invalidPDFOutput }
            context.beginPDFPage(nil)
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(mediaBox)
            CTFrameDraw(frame, context)
            context.endPDFPage()
            location += visible.length
        }
        context.closePDF()
    }

    private static func applyFont(_ font: CTFont, to substring: String, in text: NSMutableAttributedString, color: CGColor) {
        let range = (text.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return }
        text.addAttributes([
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
        ], range: range)
    }

    private static func summaryText(_ request: CollectionExportRequest) -> String {
        let selectedIDs = Set(request.documents.map(\.id))
        var lines: [String] = [
            "DOCULET COLLECTION EXPORT",
            "",
            "COLLECTION",
            cleanSummaryValue(request.collectionName),
            "Purpose: \(cleanSummaryValue(request.purpose))",
            "Prepared: \(request.generatedAt.formatted(date: .long, time: .shortened))",
            "Format: \(request.format.title)",
            "",
            "REQUIREMENT CHECKLIST"
        ]
        if request.requirements.isEmpty {
            lines.append("No requirements have been added to this collection.")
        } else {
            for requirement in request.requirements {
                let requiredLabel = requirement.isMandatory ? "Required" : "Optional"
                let attachment: String
                if requirement.state == "Missing" {
                    attachment = "MISSING — no document attached"
                } else if let filename = requirement.matchedDocumentFilename, let documentID = requirement.matchedDocumentID {
                    attachment = selectedIDs.contains(documentID) ? "Document: \(cleanSummaryValue(filename))" : "Document in vault, not selected: \(cleanSummaryValue(filename))"
                } else {
                    attachment = requirement.state == "Matched" ? "Matched in vault, not selected for export" : "No document attached"
                }
                lines.append("[\(requiredLabel.uppercased())] \(cleanSummaryValue(requirement.name)) — \(requirement.state.uppercased())")
                lines.append("  \(attachment)")
            }
        }

        lines += ["", "DOCUMENT INDEX"]
        if request.documents.isEmpty {
            lines.append("No matched documents were selected for export.")
        } else {
            for (index, document) in request.documents.enumerated() {
                lines.append(String(format: "%02d. %@", index + 1, cleanSummaryValue(document.originalFilename)))
                let type = document.documentTypeName ?? "Unclassified file"
                lines.append("  Type: \(cleanSummaryValue(type)) · \(document.fileSize.formatted(.byteCount(style: .file)))")
                if !document.requirementNames.isEmpty {
                    lines.append("  For: \(document.requirementNames.map(cleanSummaryValue).joined(separator: ", "))")
                }
                if request.format == .combinedPDF {
                    let ext = document.sourceURL.pathExtension.lowercased()
                    if ext == "pdf" {
                        lines.append("  Included as PDF pages")
                    } else if isImageExtension(ext) {
                        lines.append(request.includeImagesAsPDFPages ? "  Converted to PDF page(s)" : "  Not included as PDF pages; image conversion was off")
                    } else {
                        lines.append("  ZIP-only file type; not included in this PDF")
                    }
                } else {
                    lines.append("  Original file included")
                }
            }
        }
        lines += ["", "This export is a copy. Original files in Doculet were not changed."]
        return lines.joined(separator: "\n")
    }

    private static func cleanSummaryValue(_ value: String) -> String {
        value.unicodeScalars.map { CharacterSet.controlCharacters.contains($0) ? " " : String($0) }.joined()
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func safeCollectionName(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " _-"))
        let base = String(value.unicodeScalars.filter { allowed.contains($0) })
            .trimmingCharacters(in: CharacterSet(charactersIn: " ._-"))
            .replacingOccurrences(of: " ", with: "_")
        return base.isEmpty ? "Doculet_Collection" : base
    }

    private static func safeOriginalFilename(_ value: String) -> String {
        let leaf = URL(fileURLWithPath: value).lastPathComponent
        let filtered = String(leaf.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0 != "/" && $0 != "\\" })
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return filtered.isEmpty || filtered == "." || filtered == ".." ? "Document" : filtered
    }

    private static func uniqueFilename(_ value: String, used: inout Set<String>) -> String {
        let filename = safeOriginalFilename(value)
        let url = URL(fileURLWithPath: filename)
        let base = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var candidate = filename
        var suffix = 2
        while used.contains(candidate.lowercased()) {
            let stem = "\(base) (\(suffix))"
            candidate = ext.isEmpty ? stem : "\(stem).\(ext)"
            suffix += 1
        }
        used.insert(candidate.lowercased())
        return candidate
    }

    private static func isImageExtension(_ value: String) -> Bool {
        guard let type = UTType(filenameExtension: value) else { return false }
        return type.conforms(to: .image)
    }

    private static func applyExportProtection(to url: URL) throws {
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: url.path)
        #endif
    }
}

nonisolated private struct StoredZIPArchive {
    private struct CentralEntry {
        let name: Data
        let crc: UInt32
        let size: UInt32
        let offset: UInt32
    }

    static func write(entries: [(URL, String)], to destination: URL) throws {
        guard entries.count <= Int(UInt16.max) else { throw CollectionExportError.archiveTooLarge }
        guard FileManager.default.createFile(atPath: destination.path, contents: nil),
              let output = try? FileHandle(forWritingTo: destination) else { throw CollectionExportError.couldNotCreateExport }
        defer { try? output.close() }
        var offset: UInt64 = 0
        var centralEntries: [CentralEntry] = []

        for (sourceURL, archivePath) in entries {
            try Task.checkCancellation()
            guard !archivePath.hasPrefix("/"), !archivePath.split(separator: "/").contains("..") else {
                throw CollectionExportError.invalidArchivePath
            }
            let filename = Data(archivePath.utf8)
            guard filename.count <= Int(UInt16.max) else { throw CollectionExportError.invalidArchivePath }
            let (crc, size) = try checksumAndSize(for: sourceURL)
            guard size <= UInt64(UInt32.max), offset <= UInt64(UInt32.max) else { throw CollectionExportError.archiveTooLarge }
            let entry = CentralEntry(name: filename, crc: crc, size: UInt32(size), offset: UInt32(offset))

            var header = Data()
            appendUInt32(0x04034b50, to: &header)
            appendUInt16(20, to: &header)
            appendUInt16(0x0800, to: &header)
            appendUInt16(0, to: &header)
            appendUInt16(0, to: &header)
            appendUInt16(0x0021, to: &header)
            appendUInt32(crc, to: &header)
            appendUInt32(UInt32(size), to: &header)
            appendUInt32(UInt32(size), to: &header)
            appendUInt16(UInt16(filename.count), to: &header)
            appendUInt16(0, to: &header)
            try write(header, to: output, offset: &offset)
            try write(filename, to: output, offset: &offset)
            try streamFile(sourceURL, to: output, offset: &offset)
            centralEntries.append(entry)
        }

        guard offset <= UInt64(UInt32.max) else { throw CollectionExportError.archiveTooLarge }
        let centralOffset = UInt32(offset)
        for entry in centralEntries {
            var header = Data()
            appendUInt32(0x02014b50, to: &header)
            appendUInt16(0x0314, to: &header)
            appendUInt16(20, to: &header)
            appendUInt16(0x0800, to: &header)
            appendUInt16(0, to: &header)
            appendUInt16(0, to: &header)
            appendUInt16(0x0021, to: &header)
            appendUInt32(entry.crc, to: &header)
            appendUInt32(entry.size, to: &header)
            appendUInt32(entry.size, to: &header)
            appendUInt16(UInt16(entry.name.count), to: &header)
            appendUInt16(0, to: &header)
            appendUInt16(0, to: &header)
            appendUInt16(0, to: &header)
            appendUInt16(0, to: &header)
            appendUInt32(0x81a40000, to: &header)
            appendUInt32(entry.offset, to: &header)
            try write(header, to: output, offset: &offset)
            try write(entry.name, to: output, offset: &offset)
        }
        let centralSize = offset - UInt64(centralOffset)
        guard centralSize <= UInt64(UInt32.max), offset <= UInt64(UInt32.max) else { throw CollectionExportError.archiveTooLarge }
        var footer = Data()
        appendUInt32(0x06054b50, to: &footer)
        appendUInt16(0, to: &footer)
        appendUInt16(0, to: &footer)
        appendUInt16(UInt16(centralEntries.count), to: &footer)
        appendUInt16(UInt16(centralEntries.count), to: &footer)
        appendUInt32(UInt32(centralSize), to: &footer)
        appendUInt32(centralOffset, to: &footer)
        appendUInt16(0, to: &footer)
        try write(footer, to: output, offset: &offset)
    }

    private static func checksumAndSize(for url: URL) throws -> (UInt32, UInt64) {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        var crc: UInt32 = 0xffffffff
        var size: UInt64 = 0
        while let chunk = try input.read(upToCount: 1_048_576), !chunk.isEmpty {
            try Task.checkCancellation()
            size += UInt64(chunk.count)
            for byte in chunk { crc = (crc >> 8) ^ crcTable[Int((crc ^ UInt32(byte)) & 0xff)] }
            if size > UInt64(UInt32.max) { throw CollectionExportError.archiveTooLarge }
        }
        return (crc ^ 0xffffffff, size)
    }

    private static func streamFile(_ url: URL, to output: FileHandle, offset: inout UInt64) throws {
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        while let chunk = try input.read(upToCount: 1_048_576), !chunk.isEmpty {
            try Task.checkCancellation()
            try write(chunk, to: output, offset: &offset)
        }
    }

    private static func write(_ data: Data, to handle: FileHandle, offset: inout UInt64) throws {
        try handle.write(contentsOf: data)
        offset += UInt64(data.count)
        if offset > UInt64(UInt32.max) { throw CollectionExportError.archiveTooLarge }
    }

    private static func appendUInt16(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value & 0xff))
        data.append(UInt8((value >> 8) & 0xff))
    }

    private static func appendUInt32(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0xff))
        data.append(UInt8((value >> 8) & 0xff))
        data.append(UInt8((value >> 16) & 0xff))
        data.append(UInt8((value >> 24) & 0xff))
    }

    private static let crcTable: [UInt32] = (0..<256).map { value in
        var crc = UInt32(value)
        for _ in 0..<8 { crc = (crc & 1) == 1 ? 0xedb88320 ^ (crc >> 1) : crc >> 1 }
        return crc
    }
}
