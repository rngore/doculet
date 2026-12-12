import Foundation
import Observation
import SwiftData

enum DocumentImportPhase: Equatable {
    case chooseSource
    case preparing
    case review
    case importing
    case complete
}

@Observable
@MainActor
final class DocumentImportViewModel {
    private(set) var phase: DocumentImportPhase = .chooseSource
    private(set) var files: [StagedImportFile] = []
    private(set) var progress = 0.0
    private(set) var progressMessage = ""
    private(set) var importedCount = 0
    private(set) var importedSummaries: [ImportedDocumentSummary] = []
    private(set) var errorMessage: String?

    @ObservationIgnored private let service: DocumentImportService
    @ObservationIgnored private var operationTask: Task<Void, Never>?

    var duplicateCount: Int { files.filter { $0.duplicateOfFilename != nil }.count }
    var importableCount: Int { files.count - duplicateCount }

    init(context: ModelContext, storage: FileStorageService) {
        self.service = DocumentImportService(context: context, storage: storage, intelligence: DocumentIntelligenceService())
    }

    func prepare(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        errorMessage = nil
        progress = 0
        phase = .preparing
        operationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let stagedFiles = try await service.stage(urls) { [weak self] value, message in
                    self?.progress = value
                    self?.progressMessage = message
                }
                guard !Task.isCancelled else { throw CancellationError() }
                files.append(contentsOf: markSessionDuplicates(stagedFiles))
                phase = .review
            } catch is CancellationError {
                await clearStagedFiles()
                phase = .chooseSource
            } catch {
                errorMessage = error.localizedDescription
                await clearStagedFiles()
                phase = .chooseSource
            }
        }
    }

    func prepareScannedPDF(_ data: Data, filename: String) {
        errorMessage = nil
        progress = 0.25
        progressMessage = "Preparing scanned pages"
        phase = .preparing
        operationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let staged = try await service.stageScannedPDF(data, filename: filename)
                guard !Task.isCancelled else {
                    try? await service.discard(staged)
                    throw CancellationError()
                }
                files.append(contentsOf: markSessionDuplicates([staged]))
                progress = 1
                phase = .review
            } catch is CancellationError {
                phase = files.isEmpty ? .chooseSource : .review
            } catch {
                errorMessage = error.localizedDescription
                phase = files.isEmpty ? .chooseSource : .review
            }
        }
    }

    func remove(_ file: StagedImportFile) {
        Task {
            do { try await service.discard(file) }
            catch { errorMessage = "This temporary preview couldn’t be cleared. Please close and reopen the import sheet." }
            files.removeAll { $0.id == file.id }
            if files.isEmpty { phase = .chooseSource }
        }
    }

    func importReviewedFiles() {
        guard !files.isEmpty else { return }
        errorMessage = nil
        progress = 0
        phase = .importing
        operationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await service.importFiles(files) { [weak self] value, message in
                    self?.progress = value
                    self?.progressMessage = message
                }
                importedCount = result.importedCount
                importedSummaries = result.summaries
                phase = .complete
            } catch is CancellationError {
                errorMessage = "Import cancelled. No original files were changed."
                phase = .review
            } catch {
                errorMessage = error.localizedDescription
                phase = .review
            }
        }
    }

    func cancelAndCleanUp() async {
        operationTask?.cancel()
        await operationTask?.value
        await clearStagedFiles()
        files = []
        phase = .chooseSource
        progress = 0
        importedCount = 0
        importedSummaries = []
    }

    func resetForNewImport() {
        guard phase == .complete || files.isEmpty else { return }
        phase = .chooseSource
        files = []
        progress = 0
        progressMessage = ""
        importedCount = 0
        importedSummaries = []
        errorMessage = nil
    }

    func dismissError() { errorMessage = nil }
    func showError(_ message: String) { errorMessage = message }

    private func markSessionDuplicates(_ staged: [StagedImportFile]) -> [StagedImportFile] {
        var known = Set(files.map(\.sha256))
        return staged.map { file in
            var result = file
            if result.duplicateOfFilename == nil, known.contains(result.sha256) {
                result.duplicateOfFilename = files.first(where: { $0.sha256 == result.sha256 })?.originalFilename ?? result.originalFilename
            }
            known.insert(result.sha256)
            return result
        }
    }

    private func clearStagedFiles() async {
        for file in files { try? await service.discard(file) }
        files = []
        try? await service.discardAllStaged()
    }
}
