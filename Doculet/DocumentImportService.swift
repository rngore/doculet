import Foundation
import SwiftData

struct ImportedDocumentSummary: Identifiable, Sendable {
    let id = UUID()
    let filename: String
    let classification: String
    let confidence: Double
    let needsReview: Bool
}

struct DocumentImportBatchResult: Sendable {
    let importedCount: Int
    let summaries: [ImportedDocumentSummary]
}

@MainActor
final class DocumentImportService {
    private let context: ModelContext
    private let storage: FileStorageService
    private let intelligence: DocumentIntelligenceService

    init(context: ModelContext, storage: FileStorageService, intelligence: DocumentIntelligenceService) {
        self.context = context
        self.storage = storage
        self.intelligence = intelligence
    }

    func stage(_ urls: [URL], progress: @escaping @MainActor @Sendable (Double, String) -> Void) async throws -> [StagedImportFile] {
        let existing = try await storedDocumentsWithHashes()
        var hashes = Dictionary(grouping: existing, by: \.sha256)
        var stagedFiles: [StagedImportFile] = []

        do {
            for (index, url) in urls.enumerated() {
                try Task.checkCancellation()
                progress(Double(index) / Double(max(urls.count, 1)), "Preparing \(url.lastPathComponent)")
                let fileIndex = index
                var staged = try await storage.stage(url) { copied, total in
                    let itemProgress = min(Double(copied) / Double(max(total, 1)), 1)
                    progress((Double(fileIndex) + itemProgress) / Double(max(urls.count, 1)), "Copying \(url.lastPathComponent) · \(Int(itemProgress * 100))%")
                }
                if let duplicate = hashes[staged.sha256]?.first {
                    staged.duplicateOfFilename = duplicate.originalFilename
                } else if let duplicate = stagedFiles.first(where: { $0.sha256 == staged.sha256 }) {
                    staged.duplicateOfFilename = duplicate.originalFilename
                }
                stagedFiles.append(staged)
                hashes[staged.sha256, default: []] = []
            }
            progress(1, "Ready to review")
            return stagedFiles
        } catch {
            for file in stagedFiles { try? await storage.discard(file) }
            throw error
        }
    }

    func stageScannedPDF(_ data: Data, filename: String = "Scanned Document.pdf") async throws -> StagedImportFile {
        let staged = try await storage.stageScannedPDF(data, filename: filename)
        do {
            let existing = try await storedDocumentsWithHashes()
            if let duplicate = existing.first(where: { $0.sha256 == staged.sha256 }) {
                var marked = staged
                marked.duplicateOfFilename = duplicate.originalFilename
                return marked
            }
            return staged
        } catch {
            try? await storage.discard(staged)
            throw error
        }
    }

    func importFiles(_ files: [StagedImportFile], progress: @escaping @MainActor @Sendable (Double, String) -> Void) async throws -> DocumentImportBatchResult {
        let importable = files.filter { $0.duplicateOfFilename == nil }
        if importable.isEmpty {
            for file in files { try await storage.discard(file) }
            progress(1, "Duplicates skipped")
            return DocumentImportBatchResult(importedCount: 0, summaries: [])
        }
        var committed: [StagedImportFile] = []
        var models: [StoredDocument] = []
        var summaries: [ImportedDocumentSummary] = []
        let customTypes = ((try? context.fetch(FetchDescriptor<StoredDocumentType>())) ?? []).map(\.definition)
        do {
            for (index, file) in importable.enumerated() {
                try Task.checkCancellation()
                progress(Double(index) / Double(importable.count), "Saving \(file.originalFilename)")
                try await storage.commit(file)
                committed.append(file)
                let storedURL = await storage.storedURL(for: file.storedFilename)
                let analysis = try await intelligence.analyze(
                    fileURL: storedURL,
                    originalFilename: file.originalFilename,
                    contentTypeIdentifier: file.contentTypeIdentifier,
                    customTypes: customTypes
                ) { value, message in
                    let overallProgress = (Double(index) + value) / Double(importable.count)
                    progress(overallProgress, message)
                }
                let displayFilename = analysis.suggestedFilename.isEmpty ? file.originalFilename : analysis.suggestedFilename
                let title = URL(fileURLWithPath: displayFilename).deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
                models.append(StoredDocument(
                    title: title,
                    originalFilename: file.originalFilename,
                    storedFilename: file.storedFilename,
                    fileSize: file.fileSize,
                    contentTypeIdentifier: file.contentTypeIdentifier,
                    sha256: file.sha256,
                    isUnclassified: analysis.isUnclassifiedFile,
                    isScannedDocument: file.isScannedDocument,
                    documentTypeRaw: analysis.documentType?.rawValue,
                    documentTypeIdentifierRaw: analysis.typeIdentifier,
                    documentTypeDisplayName: analysis.typeDisplayName,
                    categoryRaw: analysis.categoryRaw,
                    categoryDisplayName: analysis.categoryDisplayName,
                    classificationConfidence: analysis.confidence,
                    classificationNeedsReview: analysis.needsReview,
                    classificationSourceRaw: "automated",
                    suggestedFilename: displayFilename,
                    metadataJSON: analysis.metadata.jsonString,
                    processingStateRaw: analysis.processingState,
                    processingError: analysis.processingError,
                    recognizedAt: .now
                ))
                summaries.append(ImportedDocumentSummary(
                    filename: displayFilename,
                    classification: analysis.typeDisplayName ?? (analysis.isUnclassifiedFile ? "Unclassified file" : "Needs Review"),
                    confidence: analysis.confidence,
                    needsReview: analysis.needsReview
                ))
            }
            try Task.checkCancellation()
            for model in models { context.insert(model) }
            try Task.checkCancellation()
            try context.save()
            for file in files where file.duplicateOfFilename != nil { try? await storage.discard(file) }
            progress(1, "Import complete")
            return DocumentImportBatchResult(importedCount: models.count, summaries: summaries)
        } catch {
            for model in models { context.delete(model) }
            for file in committed { try? await storage.restoreStagedFile(file) }
            throw error
        }
    }

    func discard(_ file: StagedImportFile) async throws { try await storage.discard(file) }
    func discardAllStaged() async throws { try await storage.discardAllStaged() }

    private func storedDocumentsWithHashes() async throws -> [StoredDocument] {
        let documents = try context.fetch(FetchDescriptor<StoredDocument>())
        var didUpdate = false
        for document in documents where document.sha256.isEmpty {
            let url = await storage.storedURL(for: document.storedFilename)
            guard FileManager.default.fileExists(atPath: url.path), let digest = try? await storage.sha256(of: url) else { continue }
            document.sha256 = digest
            didUpdate = true
        }
        if didUpdate { try? context.save() }
        return documents
    }
}
