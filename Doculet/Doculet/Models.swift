import Foundation
import SwiftData

@Model
final class StoredDocument {
    var id: UUID
    var title: String
    var originalFilename: String
    var storedFilename: String
    var importedAt: Date
    var fileSize: Int64
    var collectionName: String?
    var contentTypeIdentifier: String = "public.data"
    var sha256: String = ""
    var isUnclassified: Bool = true
    var isScannedDocument: Bool = false
    var documentTypeRaw: String? = nil
    var documentTypeIdentifierRaw: String? = nil
    var documentTypeDisplayName: String? = nil
    var categoryRaw: String? = nil
    var categoryDisplayName: String? = nil
    var classificationConfidence: Double = 0
    var classificationNeedsReview: Bool = true
    var classificationSourceRaw: String = "automated"
    var suggestedFilename: String = ""
    var metadataJSON: String = "{}"
    var processingStateRaw: String = "unprocessed"
    var processingError: String? = nil
    var recognizedAt: Date? = nil

    init(title: String, originalFilename: String, storedFilename: String, importedAt: Date = .now, fileSize: Int64, collectionName: String? = nil, contentTypeIdentifier: String = "public.data", sha256: String = "", isUnclassified: Bool = true, isScannedDocument: Bool = false, documentTypeRaw: String? = nil, documentTypeIdentifierRaw: String? = nil, documentTypeDisplayName: String? = nil, categoryRaw: String? = nil, categoryDisplayName: String? = nil, classificationConfidence: Double = 0, classificationNeedsReview: Bool = true, classificationSourceRaw: String = "automated", suggestedFilename: String = "", metadataJSON: String = "{}", processingStateRaw: String = "unprocessed", processingError: String? = nil, recognizedAt: Date? = nil) {
        self.id = UUID()
        self.title = title
        self.originalFilename = originalFilename
        self.storedFilename = storedFilename
        self.importedAt = importedAt
        self.fileSize = fileSize
        self.collectionName = collectionName
        self.contentTypeIdentifier = contentTypeIdentifier
        self.sha256 = sha256
        self.isUnclassified = isUnclassified
        self.isScannedDocument = isScannedDocument
        self.documentTypeRaw = documentTypeRaw
        self.documentTypeIdentifierRaw = documentTypeIdentifierRaw ?? documentTypeRaw
        self.documentTypeDisplayName = documentTypeDisplayName
        self.categoryRaw = categoryRaw
        self.categoryDisplayName = categoryDisplayName
        self.classificationConfidence = classificationConfidence
        self.classificationNeedsReview = classificationNeedsReview
        self.classificationSourceRaw = classificationSourceRaw
        self.suggestedFilename = suggestedFilename
        self.metadataJSON = metadataJSON
        self.processingStateRaw = processingStateRaw
        self.processingError = processingError
        self.recognizedAt = recognizedAt
    }
}

@Model
final class StoredDocumentType {
    var id: UUID
    var identifier: String
    var displayName: String
    var categoryRaw: String
    var categoryDisplayName: String
    var aliasesJSON: String
    var createdAt: Date

    init(id: UUID = UUID(), identifier: String? = nil, displayName: String, categoryRaw: String, categoryDisplayName: String? = nil, aliases: [String] = [], createdAt: Date = .now) {
        self.id = id
        self.identifier = identifier ?? "custom:\(id.uuidString.lowercased())"
        self.displayName = displayName
        self.categoryRaw = categoryRaw
        self.categoryDisplayName = categoryDisplayName ?? DocumentCategory(rawValue: categoryRaw)?.displayName ?? categoryRaw
        self.aliasesJSON = (try? String(data: JSONEncoder().encode(aliases), encoding: .utf8)) ?? "[]"
        self.createdAt = createdAt
    }

    var aliases: [String] {
        guard let data = aliasesJSON.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    var definition: TaxonomyTypeDefinition {
        TaxonomyTypeDefinition(id: identifier, displayName: displayName, categoryRaw: categoryRaw, categoryDisplayName: categoryDisplayName, aliases: aliases)
    }
}

@Model
final class DocumentCollection {
    var id: UUID
    var name: String
    var purpose: String = ""
    var createdAt: Date

    init(name: String, purpose: String? = nil, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.purpose = purpose ?? name
        self.createdAt = createdAt
    }
}

@Model
final class CollectionRequirement {
    var id: UUID
    var collectionID: UUID
    var name: String
    var details: String
    var acceptedDocumentTypesJSON: String
    var acceptedDocumentTypeIdentifiersJSON: String = "[]"
    var isMandatory: Bool
    var sourceURL: String?
    var lastRetrievedAt: Date?
    var verificationStatusRaw: String = RequirementVerificationStatus.unverified.rawValue
    var expirationRelevant: Bool = false
    var allowDocumentReuse: Bool = false
    var stableKey: String? = nil
    var applicabilityRaw: String = "mandatory"
    var acceptedAliasesJSON: String = "[]"
    var alternativeGroupsJSON: String = "[]"
    var specialConditionsJSON: String = "[]"

    init(id: UUID = UUID(), collectionID: UUID, name: String, detail: String = "", acceptedDocumentTypes: [DocumentType], acceptedDocumentTypeIdentifiers: [String]? = nil, isMandatory: Bool = true, sourceURL: String? = nil, lastRetrievedAt: Date? = nil, verificationStatus: RequirementVerificationStatus = .unverified, expirationRelevant: Bool = false, allowDocumentReuse: Bool = false, stableKey: String? = nil, applicability: String? = nil, acceptedAliases: [String] = [], alternativeGroups: [String] = [], specialConditions: [String] = []) {
        self.id = id
        self.collectionID = collectionID
        self.name = name
        self.details = detail
        self.acceptedDocumentTypesJSON = Self.encodeTypes(acceptedDocumentTypes)
        self.acceptedDocumentTypeIdentifiersJSON = Self.encodeIdentifiers(acceptedDocumentTypeIdentifiers ?? acceptedDocumentTypes.map(\.rawValue))
        self.isMandatory = isMandatory
        self.sourceURL = sourceURL
        self.lastRetrievedAt = lastRetrievedAt
        self.verificationStatusRaw = verificationStatus.rawValue
        self.expirationRelevant = expirationRelevant
        self.allowDocumentReuse = allowDocumentReuse
        self.stableKey = stableKey
        self.applicabilityRaw = applicability ?? (isMandatory ? "mandatory" : "optional")
        self.acceptedAliasesJSON = Self.encodeIdentifiers(acceptedAliases)
        self.alternativeGroupsJSON = Self.encodeIdentifiers(alternativeGroups)
        self.specialConditionsJSON = Self.encodeIdentifiers(specialConditions)
    }

    var acceptedDocumentTypes: [DocumentType] {
        guard let data = acceptedDocumentTypesJSON.data(using: .utf8),
              let values = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return values.compactMap(DocumentType.init(rawValue:))
    }

    var acceptedDocumentTypeIdentifiers: [String] {
        if let data = acceptedDocumentTypeIdentifiersJSON.data(using: .utf8),
           let values = try? JSONDecoder().decode([String].self, from: data), !values.isEmpty { return values }
        return acceptedDocumentTypes.map(\.rawValue)
    }

    var verificationStatus: RequirementVerificationStatus {
        get { RequirementVerificationStatus(rawValue: verificationStatusRaw) ?? .unverified }
        set { verificationStatusRaw = newValue.rawValue }
    }

    var acceptedAliases: [String] { Self.decodeIdentifiers(acceptedAliasesJSON) }
    var alternativeGroups: [String] { Self.decodeIdentifiers(alternativeGroupsJSON) }
    var specialConditions: [String] { Self.decodeIdentifiers(specialConditionsJSON) }

    private static func encodeTypes(_ types: [DocumentType]) -> String {
        guard let data = try? JSONEncoder().encode(types.map(\.rawValue)), let value = String(data: data, encoding: .utf8) else { return "[]" }
        return value
    }

    private static func encodeIdentifiers(_ values: [String]) -> String {
        guard let data = try? JSONEncoder().encode(values), let value = String(data: data, encoding: .utf8) else { return "[]" }
        return value
    }

    private static func decodeIdentifiers(_ value: String) -> [String] {
        guard let data = value.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }
}

@Model
final class RequirementSource {
    var id: UUID
    var requirementID: UUID
    var title: String
    var url: String
    var lastRetrievedAt: Date?
    var verificationStatusRaw: String = RequirementVerificationStatus.unverified.rawValue
    var sourceTrustStatusRaw: String = "user-provided"

    init(id: UUID = UUID(), requirementID: UUID, title: String, url: String, lastRetrievedAt: Date? = nil, verificationStatus: RequirementVerificationStatus = .unverified, sourceTrustStatus: String = "user-provided") {
        self.id = id
        self.requirementID = requirementID
        self.title = title
        self.url = url
        self.lastRetrievedAt = lastRetrievedAt
        self.verificationStatusRaw = verificationStatus.rawValue
        self.sourceTrustStatusRaw = sourceTrustStatus
    }
}

@Model
final class CollectionDocumentMatch {
    var id: UUID
    var collectionID: UUID
    var requirementID: UUID
    var documentID: UUID?
    var stateRaw: String = CollectionRequirementState.missing.rawValue
    var confidence: Double = 0
    var expiresAt: Date?
    var isManual: Bool = false
    var updatedAt: Date

    init(id: UUID = UUID(), collectionID: UUID, requirementID: UUID, documentID: UUID? = nil, state: CollectionRequirementState = .missing, confidence: Double = 0, expiresAt: Date? = nil, isManual: Bool = false, updatedAt: Date = .now) {
        self.id = id
        self.collectionID = collectionID
        self.requirementID = requirementID
        self.documentID = documentID
        self.stateRaw = state.rawValue
        self.confidence = confidence
        self.expiresAt = expiresAt
        self.isManual = isManual
        self.updatedAt = updatedAt
    }

    var state: CollectionRequirementState {
        get { CollectionRequirementState(rawValue: stateRaw) ?? .needsVerification }
        set { stateRaw = newValue.rawValue }
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case home, vault, collections, settings
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .home: "house"
        case .vault: "doc.text"
        case .collections: "square.grid.2x2"
        case .settings: "gearshape"
        }
    }
}
