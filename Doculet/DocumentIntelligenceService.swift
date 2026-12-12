import Foundation
import PDFKit
import UniformTypeIdentifiers
import Vision
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

nonisolated struct DocumentAnalysisResult: Sendable {
    let documentType: DocumentType?
    let typeIdentifier: String?
    let typeDisplayName: String?
    let category: DocumentCategory?
    let categoryRaw: String?
    let categoryDisplayName: String?
    let confidence: Double
    let needsReview: Bool
    let isUnclassifiedFile: Bool
    let metadata: ExtractedDocumentMetadata
    let suggestedFilename: String
    let processingState: String
    let processingError: String?
}

actor DocumentIntelligenceService {
    private let classifier: DocumentClassificationEngine
    private let metadataExtractor: DocumentMetadataExtractor
    private let filenameGenerator: SuggestedFilenameGenerator

    init(classifier: DocumentClassificationEngine = DocumentClassificationEngine(), metadataExtractor: DocumentMetadataExtractor = DocumentMetadataExtractor(), filenameGenerator: SuggestedFilenameGenerator = SuggestedFilenameGenerator()) {
        self.classifier = classifier
        self.metadataExtractor = metadataExtractor
        self.filenameGenerator = filenameGenerator
    }

    func analyze(
        fileURL: URL,
        originalFilename: String,
        contentTypeIdentifier: String,
        customTypes: [TaxonomyTypeDefinition] = [],
        progress: @escaping @MainActor @Sendable (Double, String) -> Void
    ) async throws -> DocumentAnalysisResult {
        let type = UTType(contentTypeIdentifier)
        let isPDF = type?.conforms(to: .pdf) == true || URL(fileURLWithPath: originalFilename).pathExtension.lowercased() == "pdf"
        let isImage = type?.conforms(to: .image) == true || Self.imageExtensions.contains(URL(fileURLWithPath: originalFilename).pathExtension.lowercased())

        guard isPDF || isImage else {
            await progress(1, "Keeping \(originalFilename) unclassified")
            return DocumentAnalysisResult(
                documentType: nil,
                typeIdentifier: nil,
                typeDisplayName: nil,
                category: .other,
                categoryRaw: DocumentCategory.other.rawValue,
                categoryDisplayName: DocumentCategory.other.displayName,
                confidence: 0,
                needsReview: false,
                isUnclassifiedFile: true,
                metadata: .init(),
                suggestedFilename: originalFilename,
                processingState: "unclassified",
                processingError: nil
            )
        }

        do {
            let text: String
            if isPDF {
                text = try await extractPDFText(at: fileURL, progress: progress)
            } else {
                await progress(0.08, "Reading image text")
                text = try recognizeText(in: fileURL)
                await progress(0.78, "Classifying document")
            }
            try Task.checkCancellation()

            let candidateMetadata = metadataExtractor.extract(from: text)
            let classification = classifier.classify(text: text, metadata: candidateMetadata, customTypes: customTypes)
            let metadata = metadataExtractor.extract(from: text, documentType: classification.documentType)
            let suggestedFilename: String
            if let documentType = classification.documentType {
                suggestedFilename = filenameGenerator.filename(type: documentType, metadata: metadata, originalFilename: originalFilename)
            } else if let typeName = classification.displayName {
                let ext = URL(fileURLWithPath: originalFilename).pathExtension
                let token = typeName.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "_")
                suggestedFilename = ext.isEmpty ? token : "\(token).\(ext.lowercased())"
            } else {
                suggestedFilename = originalFilename
            }
            await progress(1, classification.needsReview ? "Needs review" : "Recognized as \(classification.displayName ?? "document")")
            return DocumentAnalysisResult(
                documentType: classification.documentType,
                typeIdentifier: classification.typeIdentifier,
                typeDisplayName: classification.displayName,
                category: classification.category,
                categoryRaw: classification.categoryRaw,
                categoryDisplayName: classification.categoryRaw.map { DocumentCategory(rawValue: $0)?.displayName ?? customTypes.first(where: { $0.id == classification.typeIdentifier })?.categoryDisplayName ?? $0 },
                confidence: classification.confidence,
                needsReview: classification.needsReview,
                isUnclassifiedFile: false,
                metadata: metadata,
                suggestedFilename: suggestedFilename,
                processingState: classification.needsReview ? "needsReview" : "completed",
                processingError: text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No readable text was found. You can review the file and set its type manually." : nil
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            await progress(1, "Needs review")
            return DocumentAnalysisResult(
                documentType: nil,
                typeIdentifier: nil,
                typeDisplayName: nil,
                category: nil,
                categoryRaw: nil,
                categoryDisplayName: nil,
                confidence: 0,
                needsReview: true,
                isUnclassifiedFile: false,
                metadata: .init(),
                suggestedFilename: originalFilename,
                processingState: "needsReview",
                processingError: "The document couldn’t be read automatically: \(error.localizedDescription)"
            )
        }
    }

    private func extractPDFText(at url: URL, progress: @escaping @MainActor @Sendable (Double, String) -> Void) async throws -> String {
        guard let document = PDFDocument(url: url), document.pageCount > 0 else {
            throw DocumentIntelligenceError.unreadableDocument
        }
        var pageTexts: [String] = []
        for index in 0..<document.pageCount {
            try Task.checkCancellation()
            let page = document.page(at: index)
            let embeddedText = page?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if embeddedText.filter(\.isLetterOrNumber).count >= 48 {
                pageTexts.append(embeddedText)
                await progress(Double(index + 1) / Double(document.pageCount), "Reading PDF page \(index + 1) of \(document.pageCount)")
                continue
            }
            guard let page, let image = renderedImage(for: page) else {
                pageTexts.append(embeddedText)
                await progress(Double(index + 1) / Double(document.pageCount), "Reading PDF page \(index + 1) of \(document.pageCount)")
                continue
            }
            let scannedText = try recognizeText(in: image)
            pageTexts.append([embeddedText, scannedText].filter { !$0.isEmpty }.joined(separator: "\n"))
            await progress(Double(index + 1) / Double(document.pageCount), "Recognizing page \(index + 1) of \(document.pageCount)")
        }
        return pageTexts.joined(separator: "\n")
    }

    private func recognizeText(in url: URL) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(url: url, options: [:]).perform([request])
        return orderedText(from: request.results ?? [])
    }

    private func recognizeText(in image: CGImage) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        return orderedText(from: request.results ?? [])
    }

    private func renderedImage(for page: PDFPage) -> CGImage? {
        let thumbnail = page.thumbnail(of: CGSize(width: 1800, height: 2400), for: .mediaBox)
        #if canImport(UIKit)
        return thumbnail.cgImage
        #elseif canImport(AppKit)
        return thumbnail.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #else
        return nil
        #endif
    }

    private func orderedText(from observations: [VNRecognizedTextObservation]) -> String {
        observations
            .sorted { $0.boundingBox.midY > $1.boundingBox.midY }
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }

    private static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp"]
}

private enum DocumentIntelligenceError: Error {
    case unreadableDocument
}

nonisolated private extension Character {
    var isLetterOrNumber: Bool { isLetter || isNumber }
}
