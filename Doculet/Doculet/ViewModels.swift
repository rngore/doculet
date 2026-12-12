import Foundation
import Observation
import SwiftData

@Observable
@MainActor
final class LibraryViewModel {
    private(set) var documents: [StoredDocument] = []
    private(set) var collections: [DocumentCollection] = []
    private(set) var requirements: [CollectionRequirement] = []
    private(set) var requirementSources: [RequirementSource] = []
    private(set) var collectionMatches: [CollectionDocumentMatch] = []
    private(set) var customDocumentTypes: [StoredDocumentType] = []
    var errorMessage: String?
    private(set) var isLoading = false

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let store: FileStorageService
    @ObservationIgnored private let collectionMatcher = CollectionMatcher()

    init(context: ModelContext, store: FileStorageService) {
        self.context = context
        self.store = store
        refresh()
    }

    func refresh() {
        isLoading = true
        do {
            documents = try context.fetch(FetchDescriptor<StoredDocument>(sortBy: [SortDescriptor(\.importedAt, order: .reverse)]))
            collections = try context.fetch(FetchDescriptor<DocumentCollection>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)]))
            requirements = try context.fetch(FetchDescriptor<CollectionRequirement>())
            requirementSources = try context.fetch(FetchDescriptor<RequirementSource>())
            collectionMatches = try context.fetch(FetchDescriptor<CollectionDocumentMatch>())
            customDocumentTypes = try context.fetch(FetchDescriptor<StoredDocumentType>(sortBy: [SortDescriptor(\.displayName)]))
            try reconcileCollectionMatches()
            errorMessage = nil
        } catch {
            errorMessage = "Your library couldn’t be loaded. Please try again."
        }
        isLoading = false
    }

    func delete(_ document: StoredDocument) {
        Task { _ = await deleteDocuments([document]) }
    }

    @discardableResult
    func deleteDocuments(_ documentsToDelete: [StoredDocument]) async -> Bool {
        guard !documentsToDelete.isEmpty else { return true }
        var stagedNames: [String] = []
        do {
            for document in documentsToDelete {
                if try await store.stageDeletion(named: document.storedFilename) {
                    stagedNames.append(document.storedFilename)
                }
            }
            for document in documentsToDelete { context.delete(document) }
            try context.save()
            refresh()
            for filename in stagedNames {
                do { try await store.finalizeDeletion(named: filename) }
                catch { errorMessage = "Documents were removed, but a temporary file couldn’t be cleaned up." }
            }
            return true
        } catch {
            context.rollback()
            for filename in stagedNames.reversed() { try? await store.restoreDeletion(named: filename) }
            refresh()
            errorMessage = "The selected documents couldn’t be deleted. Your files were kept safe. Please try again."
            return false
        }
    }

    func storedFileURL(for document: StoredDocument) async -> URL? {
        try? await resolveStoredFileURL(for: document)
    }

    func resolveStoredFileURL(for document: StoredDocument) async throws -> URL {
        let url = await store.storedURL(for: document.storedFilename)
        return try DocumentPreviewFileResolver().resolve(url)
    }

    func createCollection(named rawName: String) {
        createCollection(purpose: rawName)
    }

    func createCollection(purpose rawPurpose: String) {
        let purpose = rawPurpose.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !purpose.isEmpty else { return }
        guard !collections.contains(where: { ($0.purpose.isEmpty ? $0.name : $0.purpose).localizedCaseInsensitiveCompare(purpose) == .orderedSame }) else {
            errorMessage = "A collection with that name already exists."
            return
        }
        context.insert(DocumentCollection(name: purpose, purpose: purpose))
        saveAndRefresh()
    }

    func createPassportCollection(using service: RequirementTemplateService = RequirementTemplateService()) {
        do {
            let template = try service.indianPassportTemplate()
            let title = template.name
            guard !collections.contains(where: { $0.name.localizedCaseInsensitiveCompare(title) == .orderedSame }) else {
                errorMessage = "An Indian Passport collection already exists."
                return
            }
            let collection = DocumentCollection(name: title, purpose: template.purpose)
            context.insert(collection)
            let reviewedAt = ISO8601DateFormatter().date(from: "\(template.lastReviewed)T00:00:00Z")
            for item in template.requirements {
                let sourceURL = item.sourceURL ?? template.sourceURL
                let types = item.acceptedDocumentTypeIdentifiers.compactMap(DocumentType.init(rawValue:))
                let requirement = CollectionRequirement(
                    collectionID: collection.id,
                    name: item.name,
                    detail: item.description,
                    acceptedDocumentTypes: types,
                    acceptedDocumentTypeIdentifiers: item.acceptedDocumentTypeIdentifiers,
                    isMandatory: item.isMandatory,
                    sourceURL: sourceURL,
                    lastRetrievedAt: reviewedAt,
                    verificationStatus: .officialTemplate,
                    allowDocumentReuse: item.allowDocumentReuse,
                    stableKey: item.id,
                    applicability: item.applicability,
                    acceptedAliases: item.acceptedAliases,
                    alternativeGroups: item.alternativeGroups,
                    specialConditions: item.specialConditions
                )
                context.insert(requirement)
                context.insert(RequirementSource(
                    requirementID: requirement.id,
                    title: template.sourceName,
                    url: sourceURL,
                    lastRetrievedAt: reviewedAt,
                    sourceTrustStatus: "official-local-template"
                ))
            }
            _ = saveAndRefresh()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    func addRequirement(to collection: DocumentCollection, name rawName: String, detail rawDetail: String, acceptedTypes: [DocumentType], acceptedTypeIdentifiers: [String]? = nil, isMandatory: Bool, sourceURL rawSourceURL: String, expirationRelevant: Bool, allowDocumentReuse: Bool = false, lastRetrievedAt: Date? = nil, sourceTrustStatus: String = "user-provided") -> Bool {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let detail = rawDetail.trimmingCharacters(in: .whitespacesAndNewlines)
        let sourceURL = rawSourceURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let typeIdentifiers = acceptedTypeIdentifiers ?? acceptedTypes.map(\.rawValue)
        guard !name.isEmpty, !typeIdentifiers.isEmpty else {
            errorMessage = "Add a requirement name and at least one accepted document type."
            return false
        }
        guard !requirements.contains(where: {
            $0.collectionID == collection.id
                && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame
                && Set($0.acceptedDocumentTypeIdentifiers) == Set(typeIdentifiers)
                && $0.sourceURL == (sourceURL.isEmpty ? nil : sourceURL)
        }) else {
            errorMessage = "This requirement is already in the collection."
            return false
        }
        if !sourceURL.isEmpty {
            guard let components = URLComponents(string: sourceURL),
                  let scheme = components.scheme?.lowercased(),
                  scheme == "https" || scheme == "http",
                  components.host != nil else {
                errorMessage = "Use a valid web link for the requirement source."
                return false
            }
        }
        let requirement = CollectionRequirement(
            collectionID: collection.id,
            name: name,
            detail: detail,
            acceptedDocumentTypes: acceptedTypes,
            acceptedDocumentTypeIdentifiers: typeIdentifiers,
            isMandatory: isMandatory,
            sourceURL: sourceURL.isEmpty ? nil : sourceURL,
            lastRetrievedAt: lastRetrievedAt,
            expirationRelevant: expirationRelevant,
            allowDocumentReuse: allowDocumentReuse
        )
        context.insert(requirement)
        if let source = requirement.sourceURL {
            context.insert(RequirementSource(requirementID: requirement.id, title: name, url: source, lastRetrievedAt: lastRetrievedAt, sourceTrustStatus: sourceTrustStatus))
        }
        return saveAndRefresh()
    }

    func verifyRequirement(_ requirement: CollectionRequirement, checkedByUser: Bool) {
        requirement.verificationStatus = checkedByUser ? .verifiedByUser : .unverified
        for source in (try? context.fetch(FetchDescriptor<RequirementSource>())) ?? [] where source.requirementID == requirement.id {
            source.verificationStatusRaw = requirement.verificationStatus.rawValue
        }
        saveAndRefresh()
    }

    func deleteRequirement(_ requirement: CollectionRequirement) {
        for source in (try? context.fetch(FetchDescriptor<RequirementSource>())) ?? [] where source.requirementID == requirement.id { context.delete(source) }
        for match in collectionMatches where match.requirementID == requirement.id { context.delete(match) }
        context.delete(requirement)
        saveAndRefresh()
    }

    func attachDocument(_ document: StoredDocument, to requirement: CollectionRequirement) {
        if let match = collectionMatches.first(where: { $0.requirementID == requirement.id }) {
            match.documentID = document.id
            match.isManual = true
            match.state = .needsVerification
            match.updatedAt = .now
        } else {
            context.insert(CollectionDocumentMatch(collectionID: requirement.collectionID, requirementID: requirement.id, documentID: document.id, state: .needsVerification, isManual: true))
        }
        saveAndRefresh()
    }

    func clearManualDocument(for requirement: CollectionRequirement) {
        if let match = collectionMatches.first(where: { $0.requirementID == requirement.id }) {
            match.documentID = nil
            match.isManual = false
            match.state = .missing
            saveAndRefresh()
        }
    }

    func requirements(for collection: DocumentCollection) -> [CollectionRequirement] {
        requirements.filter { $0.collectionID == collection.id }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func matches(for collection: DocumentCollection) -> [CollectionDocumentMatch] {
        collectionMatches.filter { $0.collectionID == collection.id }
    }

    func source(for requirement: CollectionRequirement) -> RequirementSource? {
        requirementSources.first { $0.requirementID == requirement.id }
    }

    func document(id: UUID?) -> StoredDocument? {
        guard let id else { return nil }
        return documents.first { $0.id == id }
    }

    func documentTypeName(for identifier: String) -> String {
        DocumentType(rawValue: identifier)?.displayName ?? customDocumentTypes.first(where: { $0.identifier == identifier })?.displayName ?? identifier
    }

    func progress(for collection: DocumentCollection) -> CollectionProgress {
        let reqs = requirements(for: collection)
        let snapshots = reqs.map(matchingSnapshot)
        let decisions = matches(for: collection).map {
            CollectionMatchDecision(requirementID: $0.requirementID, documentID: $0.documentID, state: $0.state, confidence: $0.confidence, expiresAt: $0.expiresAt, isManual: $0.isManual)
        }
        return collectionMatcher.progress(requirements: snapshots, decisions: decisions)
    }

    func delete(_ collection: DocumentCollection) {
        for document in documents where document.collectionName == collection.name {
            document.collectionName = nil
        }
        context.delete(collection)
        for requirement in requirements where requirement.collectionID == collection.id { deleteRequirementRecords(requirement) }
        saveAndRefresh()
    }

    func move(_ document: StoredDocument, to collection: DocumentCollection?) {
        document.collectionName = collection?.name
        saveAndRefresh()
    }

    func updateClassification(_ document: StoredDocument, typeIdentifier: String?, filename: String) {
        let originalExtension = URL(fileURLWithPath: document.originalFilename).pathExtension
        let leafName = URL(fileURLWithPath: filename).lastPathComponent
        let typedExtension = URL(fileURLWithPath: leafName).pathExtension
        let nameWithoutExtension = URL(fileURLWithPath: leafName).deletingPathExtension().lastPathComponent
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " _-."))
        let cleanBase = String(nameWithoutExtension.unicodeScalars.filter { allowed.contains($0) })
            .trimmingCharacters(in: CharacterSet(charactersIn: " ._-"))
            .replacingOccurrences(of: " ", with: "_")
        guard !cleanBase.isEmpty else {
            errorMessage = "Enter a filename with at least one letter or number."
            return
        }
        let safeExtension = typedExtension.isEmpty ? originalExtension : typedExtension
        let safeFilename = safeExtension.isEmpty ? cleanBase : "\(cleanBase).\(safeExtension.lowercased())"
        let type = typeIdentifier.flatMap(DocumentType.init(rawValue:))
        let customType = customDocumentTypes.first { $0.identifier == typeIdentifier }
            ?? ((try? context.fetch(FetchDescriptor<StoredDocumentType>())) ?? []).first { $0.identifier == typeIdentifier }
        document.documentTypeRaw = type?.rawValue
        document.documentTypeIdentifierRaw = typeIdentifier
        document.documentTypeDisplayName = type?.displayName ?? customType?.displayName
        document.categoryRaw = type?.category.rawValue ?? customType?.categoryRaw
        document.categoryDisplayName = type?.category.displayName ?? customType?.categoryDisplayName
        document.isUnclassified = typeIdentifier == nil && document.isUnclassified
        document.classificationNeedsReview = typeIdentifier == nil
        document.classificationSourceRaw = "manual"
        document.classificationConfidence = typeIdentifier == nil ? 0 : 1
        document.processingStateRaw = typeIdentifier == nil ? "needsReview" : "completed"
        document.suggestedFilename = safeFilename
        document.title = cleanBase.replacingOccurrences(of: "_", with: " ")
        saveAndRefresh()
    }

    @discardableResult
    func createOrUpdateCustomDocumentType(name: String, category: String, aliases: [String], editingIdentifier: String? = nil) -> String? {
        let taxonomy = DocumentTaxonomyService(context: context)
        do {
            if let editingIdentifier, let record = customDocumentTypes.first(where: { $0.identifier == editingIdentifier }) {
                try taxonomy.update(record, name: name, category: category, aliases: aliases)
                refresh()
                return record.identifier
            }
            let record = try taxonomy.create(name: name, category: category, aliases: aliases)
            refresh()
            return record.identifier
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    private func saveAndRefresh() -> Bool {
        do { try context.save(); refresh(); return true }
        catch { context.rollback(); refresh(); errorMessage = "Your changes couldn’t be saved. Please try again."; return false }
    }

    private func reconcileCollectionMatches() throws {
        let snapshots = requirements.map(matchingSnapshot)
        let documentSnapshots = documents.map { document in
            let metadata = ExtractedDocumentMetadata.decode(document.metadataJSON)
            return CollectionDocumentSnapshot(
                id: document.id,
                documentType: document.documentTypeRaw.flatMap(DocumentType.init(rawValue:)),
                documentTypeIdentifier: document.documentTypeIdentifierRaw ?? document.documentTypeRaw,
                confidence: document.classificationConfidence,
                needsReview: document.classificationNeedsReview,
                isUnclassified: document.isUnclassified,
                importedAt: document.importedAt,
                expiresAt: CollectionMatcher.parseExpiryDate(metadata.expiryDate),
                isReadable: {
                    let path = FileStorageService.defaultStoredURL(for: document.storedFilename).path
                    return FileManager.default.fileExists(atPath: path) && FileManager.default.isReadableFile(atPath: path)
                }()
            )
        }
        var manualIDs: [UUID: UUID] = [:]
        for match in collectionMatches {
            if match.isManual, let documentID = match.documentID { manualIDs[match.requirementID] = documentID }
        }
        let decisions = collectionMatcher.reconcile(requirements: snapshots, documents: documentSnapshots, manualDocumentIDs: manualIDs)
        let requirementIDs = Set(requirements.map(\.id))
        var changed = false
        for match in collectionMatches where !requirementIDs.contains(match.requirementID) { context.delete(match); changed = true }
        for decision in decisions {
            if let existing = collectionMatches.first(where: { $0.requirementID == decision.requirementID }) {
                let documentChanged = existing.documentID != decision.documentID
                let stateChanged = existing.state != decision.state
                let confidenceChanged = existing.confidence != decision.confidence
                let expiryChanged = existing.expiresAt != decision.expiresAt
                let manualChanged = existing.isManual != decision.isManual
                if documentChanged || stateChanged || confidenceChanged || expiryChanged || manualChanged {
                    existing.documentID = decision.documentID
                    existing.state = decision.state
                    existing.confidence = decision.confidence
                    existing.expiresAt = decision.expiresAt
                    existing.isManual = decision.isManual
                    existing.updatedAt = Date.now
                    changed = true
                }
            } else {
                let collectionID = requirements.first(where: { $0.id == decision.requirementID })?.collectionID ?? UUID()
                context.insert(CollectionDocumentMatch(collectionID: collectionID, requirementID: decision.requirementID, documentID: decision.documentID, state: decision.state, confidence: decision.confidence, expiresAt: decision.expiresAt, isManual: decision.isManual))
                changed = true
            }
        }
        if changed { try context.save() }
        collectionMatches = try context.fetch(FetchDescriptor<CollectionDocumentMatch>())
    }

    private func matchingSnapshot(_ requirement: CollectionRequirement) -> CollectionRequirementSnapshot {
        CollectionRequirementSnapshot(
            id: requirement.id,
            acceptedTypes: Set(requirement.acceptedDocumentTypes),
            isMandatory: requirement.isMandatory,
            verificationStatus: requirement.verificationStatus,
            expirationRelevant: requirement.expirationRelevant,
            acceptedTypeIdentifiers: Set(requirement.acceptedDocumentTypeIdentifiers),
            allowDocumentReuse: requirement.allowDocumentReuse
        )
    }

    private func deleteRequirementRecords(_ requirement: CollectionRequirement) {
        for source in (try? context.fetch(FetchDescriptor<RequirementSource>())) ?? [] where source.requirementID == requirement.id { context.delete(source) }
        for match in collectionMatches where match.requirementID == requirement.id { context.delete(match) }
        context.delete(requirement)
    }
}

