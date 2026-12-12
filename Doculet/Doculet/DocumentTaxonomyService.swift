import Foundation
import SwiftData

@MainActor
final class DocumentTaxonomyService {
    private let context: ModelContext

    init(context: ModelContext) { self.context = context }

    func definitions() -> [TaxonomyTypeDefinition] {
        ((try? context.fetch(FetchDescriptor<StoredDocumentType>(sortBy: [SortDescriptor(\.displayName)]))) ?? []).map(\.definition)
    }

    @discardableResult
    func create(name rawName: String, category rawCategory: String, aliases rawAliases: [String] = []) throws -> StoredDocumentType {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let categoryName = rawCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !categoryName.isEmpty else { throw TaxonomyError.missingNameOrCategory }
        let existing = (try? context.fetch(FetchDescriptor<StoredDocumentType>())) ?? []
        guard !existing.contains(where: { $0.displayName.localizedCaseInsensitiveCompare(name) == .orderedSame }) else { throw TaxonomyError.duplicateName }
        let category = DocumentCategory.allCases.first { $0.displayName.localizedCaseInsensitiveCompare(categoryName) == .orderedSame || $0.rawValue.localizedCaseInsensitiveCompare(categoryName) == .orderedSame }
        let categoryRaw = category?.rawValue ?? "custom-category:\(Self.slug(categoryName))"
        let aliases = Self.cleanAliases(rawAliases, excluding: name)
        let record = StoredDocumentType(displayName: name, categoryRaw: categoryRaw, categoryDisplayName: category?.displayName ?? categoryName, aliases: aliases)
        context.insert(record)
        try context.save()
        return record
    }

    func update(_ record: StoredDocumentType, name rawName: String, category rawCategory: String, aliases rawAliases: [String]) throws {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let categoryName = rawCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !categoryName.isEmpty else { throw TaxonomyError.missingNameOrCategory }
        let existing = (try? context.fetch(FetchDescriptor<StoredDocumentType>())) ?? []
        guard !existing.contains(where: { $0.id != record.id && $0.displayName.localizedCaseInsensitiveCompare(name) == .orderedSame }) else { throw TaxonomyError.duplicateName }
        let category = DocumentCategory.allCases.first { $0.displayName.localizedCaseInsensitiveCompare(categoryName) == .orderedSame || $0.rawValue.localizedCaseInsensitiveCompare(categoryName) == .orderedSame }
        record.displayName = name
        record.categoryRaw = category?.rawValue ?? "custom-category:\(Self.slug(categoryName))"
        record.categoryDisplayName = category?.displayName ?? categoryName
        record.aliasesJSON = (try? String(data: JSONEncoder().encode(Self.cleanAliases(rawAliases, excluding: name)), encoding: .utf8)) ?? "[]"
        for document in (try? context.fetch(FetchDescriptor<StoredDocument>())) ?? [] where document.documentTypeIdentifierRaw == record.identifier {
            document.documentTypeDisplayName = name
            document.categoryRaw = record.categoryRaw
            document.categoryDisplayName = record.categoryDisplayName
        }
        try context.save()
    }

    static func categoryRaw(for name: String) -> (raw: String, display: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let category = DocumentCategory.allCases.first(where: { $0.displayName.localizedCaseInsensitiveCompare(cleanName) == .orderedSame || $0.rawValue.localizedCaseInsensitiveCompare(cleanName) == .orderedSame }) {
            return (category.rawValue, category.displayName)
        }
        return ("custom-category:\(slug(cleanName))", cleanName)
    }

    private static func cleanAliases(_ aliases: [String], excluding name: String) -> [String] {
        var seen = Set([name.lowercased()])
        return aliases.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
    }

    private static func slug(_ value: String) -> String {
        let token = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
        return token.isEmpty ? UUID().uuidString.lowercased() : token
    }
}

enum TaxonomyError: LocalizedError {
    case missingNameOrCategory
    case duplicateName

    var errorDescription: String? {
        switch self {
        case .missingNameOrCategory: "Enter both a document type name and category."
        case .duplicateName: "A document type with that name already exists."
        }
    }
}
