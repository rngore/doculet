import Foundation

struct RequirementTemplateLibrary: Decodable, Sendable {
    let templates: [RequirementTemplate]
}

struct RequirementTemplate: Decodable, Sendable, Identifiable {
    let id: String
    let name: String
    let purpose: String
    let country: String
    let application: String
    let applicant: String
    let scheme: String
    let applicantCategory: String
    let sourceName: String
    let sourceURL: String
    let lastReviewed: String
    let disclaimer: String
    let requirements: [RequirementTemplateItem]
}

struct RequirementTemplateItem: Decodable, Sendable, Identifiable {
    let id: String
    let name: String
    let description: String
    let applicability: String
    let acceptedDocumentTypeIdentifiers: [String]
    let sourceURL: String?
    let acceptedAliases: [String]
    let alternativeGroups: [String]
    let specialConditions: [String]
    let allowDocumentReuse: Bool
    var isMandatory: Bool { applicability == "mandatory" }
}

struct RequirementTemplateService: Sendable {
    func loadTemplates(from data: Data) throws -> RequirementTemplateLibrary {
        try JSONDecoder().decode(RequirementTemplateLibrary.self, from: data)
    }

    func bundledTemplates(bundle: Bundle = .main) throws -> RequirementTemplateLibrary {
        guard let url = bundle.url(forResource: "RequirementTemplates", withExtension: "json", subdirectory: "Resources")
                ?? bundle.url(forResource: "RequirementTemplates", withExtension: "json") else {
            throw TemplateError.missingBundleResource
        }
        return try loadTemplates(from: Data(contentsOf: url))
    }

    func indianPassportTemplate(bundle: Bundle = .main) throws -> RequirementTemplate {
        guard let template = try bundledTemplates(bundle: bundle).templates.first(where: { $0.id == "india.passport.fresh.adult.normal.birth-citizen" }) else {
            throw TemplateError.passportTemplateMissing
        }
        return template
    }

    enum TemplateError: LocalizedError {
        case missingBundleResource, passportTemplateMissing
        var errorDescription: String? {
            switch self {
            case .missingBundleResource: "The local requirement library is missing from the app bundle."
            case .passportTemplateMissing: "The Indian Passport template is unavailable."
            }
        }
    }
}
