import Foundation
import Observation

enum DocumentSortOrder: String, CaseIterable, Identifiable {
    case newest, oldest, alphabetical

    var id: String { rawValue }
    var title: String {
        switch self {
        case .newest: "Newest"
        case .oldest: "Oldest"
        case .alphabetical: "A to Z"
        }
    }
}

enum DocumentRecognitionFilter: String, CaseIterable, Identifiable {
    case all, recognized, needsReview, unclassified

    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "All statuses"
        case .recognized: "Recognized"
        case .needsReview: "Needs Review"
        case .unclassified: "Unclassified"
        }
    }
}

struct DocumentCategoryGroup: Identifiable {
    let category: DocumentCategory
    let displayName: String
    let documents: [StoredDocument]
    let rawValue: String
    var id: String { rawValue }
}

struct DocumentCategoryOption: Identifiable {
    let rawValue: String
    let displayName: String
    var id: String { rawValue }
}

@Observable
@MainActor
final class DocumentVaultViewModel {
    var searchText = ""
    var selectedCategoryRaw: String?
    var recognitionFilter: DocumentRecognitionFilter = .all
    var sortOrder: DocumentSortOrder = .newest
    var isSelecting = false
    private(set) var selectedIDs = Set<UUID>()

    var hasActiveFilters: Bool {
        selectedCategoryRaw != nil || recognitionFilter != .all || sortOrder != .newest
    }

    func matchingDocuments(from documents: [StoredDocument]) -> [StoredDocument] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = documents.filter { document in
            let category = category(for: document)
            let categoryRaw = categoryRaw(for: document)
            guard selectedCategoryRaw == nil || categoryRaw == selectedCategoryRaw else { return false }
            guard matchesRecognitionFilter(document) else { return false }
            guard !query.isEmpty else { return true }
            let typeName = document.documentTypeDisplayName ?? document.documentTypeRaw.flatMap(DocumentType.init(rawValue:))?.displayName ?? document.documentTypeIdentifierRaw ?? ""
            let metadata = ExtractedDocumentMetadata.decode(document.metadataJSON)
            let searchableValues = [
                document.title,
                document.originalFilename,
                document.suggestedFilename,
                typeName,
                document.categoryDisplayName ?? category.displayName,
                document.metadataJSON,
                metadata.personName ?? "",
                metadata.organization ?? "",
                metadata.documentNumber ?? "",
                metadata.documentDate ?? "",
                metadata.amount ?? "",
                metadata.assessmentYear ?? ""
            ]
            return searchableValues.contains { $0.localizedCaseInsensitiveContains(query) }
        }
        return filtered.sorted(by: compare)
    }

    func groups(from documents: [StoredDocument]) -> [DocumentCategoryGroup] {
        let visible = matchingDocuments(from: documents)
        let grouped = Dictionary(grouping: visible, by: categoryRaw(for:))
        return grouped.keys.sorted { categoryName(for: $0, documents: visible).localizedStandardCompare(categoryName(for: $1, documents: visible)) == .orderedAscending }
            .compactMap { raw in
                guard let documents = grouped[raw], !documents.isEmpty else { return nil }
                return DocumentCategoryGroup(category: DocumentCategory(rawValue: raw) ?? .other, displayName: categoryName(for: raw, documents: documents), documents: documents, rawValue: raw)
            }
    }

    func categoryOptions(from documents: [StoredDocument]) -> [DocumentCategoryOption] {
        let rawValues = Set(documents.map(categoryRaw(for:)))
        return rawValues.map { DocumentCategoryOption(rawValue: $0, displayName: categoryName(for: $0, documents: documents)) }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    func toggleSelection(for document: StoredDocument) {
        if selectedIDs.contains(document.id) {
            selectedIDs.remove(document.id)
        } else {
            selectedIDs.insert(document.id)
        }
    }

    func selectAllVisible(from documents: [StoredDocument]) {
        selectedIDs = Set(matchingDocuments(from: documents).map(\.id))
    }

    func clearSelection() {
        selectedIDs.removeAll()
        isSelecting = false
    }

    func clearSelectedIDs() { selectedIDs.removeAll() }

    func selectedDocuments(from documents: [StoredDocument]) -> [StoredDocument] {
        documents.filter { selectedIDs.contains($0.id) }
    }

    func selectedVisibleDocuments(from documents: [StoredDocument]) -> [StoredDocument] {
        matchingDocuments(from: documents).filter { selectedIDs.contains($0.id) }
    }

    func clearFilters() {
        searchText = ""
        selectedCategoryRaw = nil
        recognitionFilter = .all
        sortOrder = .newest
    }

    func category(for document: StoredDocument) -> DocumentCategory {
        if let categoryRaw = document.categoryRaw, let category = DocumentCategory(rawValue: categoryRaw) {
            return category
        }
        if let typeRaw = document.documentTypeIdentifierRaw ?? document.documentTypeRaw, let type = DocumentType(rawValue: typeRaw) {
            return type.category
        }
        return .other
    }

    func categoryRaw(for document: StoredDocument) -> String {
        document.categoryRaw ?? (document.documentTypeIdentifierRaw ?? document.documentTypeRaw).flatMap { DocumentType(rawValue: $0)?.category.rawValue } ?? DocumentCategory.other.rawValue
    }

    private func categoryName(for raw: String, documents: [StoredDocument]) -> String {
        documents.first(where: { categoryRaw(for: $0) == raw && $0.categoryDisplayName != nil })?.categoryDisplayName
            ?? DocumentCategory(rawValue: raw)?.displayName
            ?? raw.replacingOccurrences(of: "custom-category:", with: "").replacingOccurrences(of: "-", with: " ").capitalized
    }

    private func matchesRecognitionFilter(_ document: StoredDocument) -> Bool {
        switch recognitionFilter {
        case .all:
            true
        case .recognized:
            (document.documentTypeIdentifierRaw ?? document.documentTypeRaw) != nil && !document.classificationNeedsReview
        case .needsReview:
            document.classificationNeedsReview && !document.isUnclassified
        case .unclassified:
            document.isUnclassified && (document.documentTypeIdentifierRaw ?? document.documentTypeRaw) == nil
        }
    }

    private func compare(_ left: StoredDocument, _ right: StoredDocument) -> Bool {
        switch sortOrder {
        case .newest:
            if left.importedAt == right.importedAt { return left.title.localizedStandardCompare(right.title) == .orderedAscending }
            return left.importedAt > right.importedAt
        case .oldest:
            if left.importedAt == right.importedAt { return left.title.localizedStandardCompare(right.title) == .orderedAscending }
            return left.importedAt < right.importedAt
        case .alphabetical:
            return left.title.localizedStandardCompare(right.title) == .orderedAscending
        }
    }
}
