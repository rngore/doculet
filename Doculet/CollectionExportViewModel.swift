import Observation
import Foundation
import SwiftData

@Observable
@MainActor
final class CollectionExportViewModel {
    struct Choice: Identifiable {
        let document: StoredDocument
        let requirementNames: [String]
        var isSelected: Bool
        var id: UUID { document.id }
    }

    private(set) var choices: [Choice] = []
    let requirements: [CollectionExportRequirement]
    var format: CollectionExportFormat = .combinedPDF
    var includeImagesAsPDFPages = true
    private(set) var isExporting = false
    private(set) var progressMessage: String?
    var errorMessage: String?

    @ObservationIgnored private let collection: DocumentCollection
    @ObservationIgnored private let library: LibraryViewModel
    @ObservationIgnored private let service: CollectionExportService

    var selectedCount: Int { choices.filter(\.isSelected).count }

    init(collection: DocumentCollection, library: LibraryViewModel, service: CollectionExportService = CollectionExportService()) {
        self.collection = collection
        self.library = library
        self.service = service

        let matchedRequirements = library.requirements(for: collection)
        let matchesByRequirement = Dictionary(uniqueKeysWithValues: library.matches(for: collection).map { ($0.requirementID, $0) })
        self.requirements = matchedRequirements.map { requirement in
            let match = matchesByRequirement[requirement.id]
            let document = library.document(id: match?.documentID)
            return CollectionExportRequirement(
                id: requirement.id,
                name: requirement.name,
                isMandatory: requirement.isMandatory,
                state: match?.state.title ?? CollectionRequirementState.missing.title,
                matchedDocumentID: match?.documentID,
                matchedDocumentFilename: document?.originalFilename
            )
        }

        var documentNames: [UUID: [String]] = [:]
        var orderedIDs: [UUID] = []
        for requirement in matchedRequirements {
            guard matchesByRequirement[requirement.id]?.state == .matched,
                  let documentID = matchesByRequirement[requirement.id]?.documentID,
                  library.document(id: documentID) != nil else { continue }
            if documentNames[documentID] == nil { orderedIDs.append(documentID); documentNames[documentID] = [] }
            documentNames[documentID, default: []].append(requirement.name)
        }
        self.choices = orderedIDs.compactMap { id in
            guard let document = library.document(id: id) else { return nil }
            return Choice(document: document, requirementNames: documentNames[id] ?? [], isSelected: true)
        }
    }

    func toggle(_ id: UUID) {
        guard let index = choices.firstIndex(where: { $0.id == id }) else { return }
        choices[index].isSelected.toggle()
    }

    func move(from source: IndexSet, to destination: Int) {
        let indexes = source.sorted()
        let moving = indexes.map { choices[$0] }
        for index in indexes.reversed() { choices.remove(at: index) }
        let adjustedDestination = max(0, min(choices.count, destination - indexes.filter { $0 < destination }.count))
        choices.insert(contentsOf: moving, at: adjustedDestination)
    }

    func move(_ id: UUID, offset: Int) {
        guard let index = choices.firstIndex(where: { $0.id == id }) else { return }
        let destination = index + offset
        guard choices.indices.contains(destination) else { return }
        choices.swapAt(index, destination)
    }

    func export() async throws -> CollectionExportResult {
        isExporting = true
        errorMessage = nil
        progressMessage = "Preparing export"
        defer { isExporting = false; progressMessage = nil }
        let selected = choices.filter(\.isSelected)
        var documents: [CollectionExportDocument] = []
        for choice in selected {
            guard let url = await library.storedFileURL(for: choice.document) else {
                throw CollectionExportError.missingStoredFile(choice.document.originalFilename)
            }
            let typeName = choice.document.documentTypeRaw.flatMap(DocumentType.init(rawValue:))?.displayName
            documents.append(CollectionExportDocument(
                id: choice.id,
                sourceURL: url,
                originalFilename: choice.document.originalFilename,
                documentTypeName: typeName,
                fileSize: choice.document.fileSize,
                requirementNames: choice.requirementNames
            ))
        }
        let request = CollectionExportRequest(
            collectionName: collection.name,
            purpose: collection.purpose.isEmpty ? collection.name : collection.purpose,
            generatedAt: .now,
            format: format,
            includeImagesAsPDFPages: includeImagesAsPDFPages,
            documents: documents,
            requirements: requirements
        )
        do {
            return try await service.export(request) { [weak self] message in self?.progressMessage = message }
        } catch {
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func cleanup(_ result: CollectionExportResult) {
        service.cleanup(result)
    }
}

