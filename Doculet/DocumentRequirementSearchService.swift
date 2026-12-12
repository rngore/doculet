import Foundation
import Observation

enum RequirementSearchDomain: String, CaseIterable, Identifiable, Codable, Sendable {
    case government, university, employer, insurer, healthcare, institution

    var id: String { rawValue }
    var title: String {
        switch self {
        case .government: "Government"
        case .university: "University"
        case .employer: "Employer"
        case .insurer: "Insurer"
        case .healthcare: "Healthcare provider"
        case .institution: "Other institution"
        }
    }
}

struct RequirementSearchRequest: Encodable, Sendable {
    let query: String
    let country: String
    let domain: RequirementSearchDomain
    var applicationRoute: String? = nil
    var applicantCategory: String? = nil
}

struct RequirementSearchResponse: Decodable, Sendable {
    let query: String
    let country: String
    let domain: String
    let retrievedAt: String
    let sources: [RequirementSearchSource]
    let requirements: [RequirementSearchItem]
    let uncertainties: [RequirementSearchUncertainty]
    let conflicts: [RequirementSearchConflict]
    let customCollectionAllowed: Bool
}

struct RequirementSearchSource: Decodable, Identifiable, Sendable {
    let url: String
    let title: String
    let host: String
    let retrievedAt: String
    let trustStatus: String

    var id: String { url }
}

struct RequirementSearchItem: Decodable, Identifiable, Sendable {
    let name: String
    let description: String
    let acceptedDocumentTypes: [String]
    let mandatory: Bool
    let allowDocumentReuse: Bool?
    let sourceURL: String
    let sourceTitle: String
    let lastRetrievedAt: String
    let verificationStatus: String
    let sourceStatus: String
    let evidence: String

    var id: String { "\(sourceURL)|\(name)|\(acceptedDocumentTypes.joined(separator: ","))" }

    var documentTypes: [DocumentType] {
        acceptedDocumentTypes.compactMap(DocumentType.init(rawValue:))
    }
}

struct RequirementSearchUncertainty: Decodable, Identifiable, Sendable {
    let sourceURL: String
    let reason: String
    var id: String { "\(sourceURL)|\(reason)" }
}

struct RequirementSearchConflict: Decodable, Identifiable, Sendable {
    let name: String
    let reason: String
    let sources: [RequirementSearchConflictSource]?
    var id: String { name }
}

struct RequirementSearchConflictSource: Decodable, Identifiable, Sendable {
    let sourceURL: String
    let sourceTitle: String
    let evidence: String
    var id: String { sourceURL }
}

struct RequirementSearchFailure: Sendable {
    let code: String
    let message: String
    let customCollectionAllowed: Bool
    let sources: [RequirementSearchSource]
    let uncertainties: [RequirementSearchUncertainty]
    let conflicts: [RequirementSearchConflict]
}

protocol RequirementSearching: Sendable {
    func search(_ request: RequirementSearchRequest) async throws -> RequirementSearchResponse
}

enum RequirementSearchClientError: LocalizedError {
    case missingBaseURL
    case insecureBaseURL
    case invalidResponse
    case timeout
    case networkUnavailable(String)
    case remote(RequirementSearchFailure)

    var errorDescription: String? {
        switch self {
        case .missingBaseURL: "Online search isn’t configured. You can still add your own requirements."
        case .insecureBaseURL: "Online search needs a secure server address. Use HTTPS, or localhost for development."
        case .invalidResponse: "The requirement service returned an unreadable response. Please retry."
        case .timeout: "The requirements server took too long to respond. Your search is ready to retry."
        case .networkUnavailable(let detail): "Doculet couldn’t reach the requirements server: \(detail)"
        case .remote(let failure): failure.message
        }
    }

    var allowsCustomCollection: Bool {
        if case .remote(let failure) = self { return failure.customCollectionAllowed }
        return true
    }
}

final class URLSessionRequirementSearchService: RequirementSearching, @unchecked Sendable {
    private let baseURL: URL?
    private let session: URLSession

    init(baseURL: URL? = URLSessionRequirementSearchService.configuredBaseURL(), session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func search(_ request: RequirementSearchRequest) async throws -> RequirementSearchResponse {
        guard let baseURL else { throw RequirementSearchClientError.missingBaseURL }
        guard Self.isSecureOrLoopback(baseURL) else { throw RequirementSearchClientError.insecureBaseURL }
        let endpoint = baseURL.appendingPathComponent("api/requirements/search")
        var urlRequest = URLRequest(url: endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = 35
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        urlRequest.httpBody = try JSONEncoder().encode(request)

        let (data, response) = try await session.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse else { throw RequirementSearchClientError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let payload = try? JSONDecoder().decode(ErrorEnvelope.self, from: data)
            let remote = payload?.error
            throw RequirementSearchClientError.remote(RequirementSearchFailure(
                code: remote?.code ?? "HTTP_\(http.statusCode)",
                message: remote?.message ?? "Requirements could not be verified. You can add a custom checklist.",
                customCollectionAllowed: payload?.customCollectionAllowed ?? true,
                sources: remote?.sources ?? [],
                uncertainties: remote?.uncertainties ?? [],
                conflicts: remote?.conflicts ?? []
            ))
        }
        guard let result = try? JSONDecoder().decode(RequirementSearchResponse.self, from: data) else {
            throw RequirementSearchClientError.invalidResponse
        }
        return result
    }

    static func configuredBaseURL(bundle: Bundle = .main) -> URL? {
        guard let value = bundle.object(forInfoDictionaryKey: "DOCULET_REQUIREMENTS_API_BASE_URL") as? String,
              let url = URL(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.host != nil else { return nil }
        return url
    }

    private static func isSecureOrLoopback(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), url.user == nil, url.password == nil else { return false }
        return scheme == "https" || ((host == "localhost" || host == "127.0.0.1") && scheme == "http")
    }
}

@Observable
@MainActor
final class RequirementSearchViewModel {
    private(set) var response: RequirementSearchResponse?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var customCollectionAllowed = false
    private(set) var failure: RequirementSearchFailure?
    private(set) var lastRequest: RequirementSearchRequest?
    private var activeRequestID: UUID?

    @ObservationIgnored private let service: any RequirementSearching

    init(service: (any RequirementSearching)? = nil) {
        self.service = service ?? URLSessionRequirementSearchService()
    }

    func search(query: String, country: String, domain: RequirementSearchDomain, applicationRoute: String? = nil, applicantCategory: String? = nil) async {
        let request = RequirementSearchRequest(query: query.trimmingCharacters(in: .whitespacesAndNewlines), country: country.trimmingCharacters(in: .whitespacesAndNewlines), domain: domain, applicationRoute: applicationRoute, applicantCategory: applicantCategory)
        guard !request.query.isEmpty, !request.country.isEmpty else {
            errorMessage = "Enter a purpose and country to search."
            customCollectionAllowed = true
            return
        }
        lastRequest = request
        await perform(request)
    }

    func retry() async {
        guard let lastRequest else { return }
        await perform(lastRequest)
    }

    private func perform(_ request: RequirementSearchRequest) async {
        let requestID = UUID()
        activeRequestID = requestID
        isLoading = true
        response = nil
        errorMessage = nil
        failure = nil
        customCollectionAllowed = false
        defer { if activeRequestID == requestID { isLoading = false } }
        do {
            let result = try await service.search(request)
            guard activeRequestID == requestID, !Task.isCancelled else { return }
            response = result
            customCollectionAllowed = response?.customCollectionAllowed ?? false
        } catch is CancellationError {
            if activeRequestID == requestID { errorMessage = nil }
        } catch let error as RequirementSearchClientError {
            guard activeRequestID == requestID else { return }
            errorMessage = error.localizedDescription
            customCollectionAllowed = error.allowsCustomCollection
            if case .remote(let failure) = error { self.failure = failure }
        } catch let error as URLError {
            guard activeRequestID == requestID else { return }
            errorMessage = error.code == .timedOut ? RequirementSearchClientError.timeout.localizedDescription : RequirementSearchClientError.networkUnavailable(error.localizedDescription).localizedDescription
            customCollectionAllowed = true
        } catch {
            guard activeRequestID == requestID else { return }
            errorMessage = "The requirement service failed: \(error.localizedDescription)"
            customCollectionAllowed = true
        }
    }

    func reset() {
        response = nil
        errorMessage = nil
        failure = nil
        customCollectionAllowed = false
        isLoading = false
        activeRequestID = nil
    }
}

private struct ErrorEnvelope: Decodable {
    struct RemoteError: Decodable {
        let code: String
        let message: String
        let sources: [RequirementSearchSource]?
        let uncertainties: [RequirementSearchUncertainty]?
        let conflicts: [RequirementSearchConflict]?
    }
    let error: RemoteError
    let customCollectionAllowed: Bool
}
