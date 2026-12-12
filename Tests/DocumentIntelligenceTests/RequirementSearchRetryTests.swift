import XCTest
@testable import DocumentIntelligence

final class RequirementSearchRetryTests: XCTestCase {
    @MainActor
    func testRetryRepeatsTheSameRequestAndActuallyInvokesServiceAgain() async {
        let service = RecordingRequirementService(failuresBeforeSuccess: 1)
        let viewModel = RequirementSearchViewModel(service: service)

        await viewModel.search(query: "PAN Card Application - India", country: "India", domain: .government, applicationRoute: "new", applicantCategory: "individual")
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isLoading)

        await viewModel.retry()
        let requests = await service.recordedRequests()
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].query, "PAN Card Application - India")
        XCTAssertEqual(requests[0].country, "India")
        XCTAssertEqual(requests[0].domain, .government)
        XCTAssertEqual(requests[0].applicationRoute, "new")
        XCTAssertEqual(requests[0].applicantCategory, "individual")
        XCTAssertEqual(requests[1].query, requests[0].query)
        XCTAssertEqual(requests[1].applicationRoute, requests[0].applicationRoute)
        XCTAssertNotNil(viewModel.response)
        XCTAssertNil(viewModel.errorMessage)
    }
}

private actor RecordingRequirementService: RequirementSearching {
    private var requests: [RequirementSearchRequest] = []
    private var failuresRemaining: Int

    init(failuresBeforeSuccess: Int) { failuresRemaining = failuresBeforeSuccess }

    func search(_ request: RequirementSearchRequest) async throws -> RequirementSearchResponse {
        requests.append(request)
        if failuresRemaining > 0 {
            failuresRemaining -= 1
            throw RequirementSearchClientError.remote(RequirementSearchFailure(
                code: "SEARCH_PROVIDER_FAILED",
                message: "The provider is temporarily unavailable.",
                customCollectionAllowed: true,
                sources: [],
                uncertainties: [],
                conflicts: []
            ))
        }
        return RequirementSearchResponse(query: request.query, country: request.country, domain: request.domain.rawValue, retrievedAt: "2026-12-12T00:00:00Z", sources: [], requirements: [], uncertainties: [], conflicts: [], customCollectionAllowed: true)
    }

    func recordedRequests() -> [RequirementSearchRequest] { requests }
}
