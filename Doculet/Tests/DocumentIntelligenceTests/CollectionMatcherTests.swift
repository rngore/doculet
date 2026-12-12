import XCTest
@testable import DocumentIntelligence

final class CollectionMatcherTests: XCTestCase {
    private let matcher = CollectionMatcher()
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testExactConfidentDocumentMatchesOnlyAfterRequirementWasChecked() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let document = makeDocument(type: .passport)

        let decision = matcher.reconcile(requirements: [requirement], documents: [document], now: now)[0]

        XCTAssertEqual(decision.state, .matched)
        XCTAssertEqual(decision.documentID, document.id)
        XCTAssertEqual(decision.confidence, 0.94)
        XCTAssertFalse(decision.isManual)
    }

    func testUnverifiedRequirementCannotBeCountedAsMatched() {
        let requirement = makeRequirement(types: [.passport])
        let document = makeDocument(type: .passport)

        let decision = matcher.reconcile(requirements: [requirement], documents: [document], now: now)[0]

        XCTAssertEqual(decision.state, .needsVerification)
        XCTAssertEqual(decision.documentID, document.id)
    }

    func testMissingRequirementHasNoAssignedDocument() {
        let decision = matcher.reconcile(requirements: [makeRequirement(types: [.passport])], documents: [], now: now)[0]

        XCTAssertEqual(decision.state, .missing)
        XCTAssertNil(decision.documentID)
    }

    func testUnsuitableDocumentIsNeverAutomaticallyAssigned() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let document = makeDocument(type: .panCard)

        let decision = matcher.reconcile(requirements: [requirement], documents: [document], now: now)[0]

        XCTAssertEqual(decision.state, .missing)
        XCTAssertNil(decision.documentID)
    }

    func testLowConfidenceAndReviewFlagDocumentsAreFlaggedForReview() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let lowConfidence = makeDocument(type: .passport, confidence: 0.55)
        let reviewFlagged = makeDocument(type: .passport, needsReview: true)

        let decisions = matcher.reconcile(requirements: [requirement], documents: [lowConfidence, reviewFlagged], now: now)

        XCTAssertEqual(decisions[0].state, .needsVerification)
        XCTAssertNotNil(decisions[0].documentID)
    }

    func testManualSuitableDocumentCanBeMatchedAndIsMarkedManual() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let document = makeDocument(type: .passport)

        let decision = matcher.reconcile(requirements: [requirement], documents: [document], manualDocumentIDs: [requirement.id: document.id], now: now)[0]

        XCTAssertEqual(decision.state, .matched)
        XCTAssertTrue(decision.isManual)
        XCTAssertEqual(decision.documentID, document.id)
    }

    func testManualUnsuitableDocumentRemainsNeedsVerification() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let document = makeDocument(type: .panCard)

        let decision = matcher.reconcile(requirements: [requirement], documents: [document], manualDocumentIDs: [requirement.id: document.id], now: now)[0]

        XCTAssertEqual(decision.state, .needsVerification)
        XCTAssertTrue(decision.isManual)
    }

    func testDeletedManualDocumentReturnsRequirementToMissing() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let deletedDocumentID = UUID()
        let decision = matcher.reconcile(requirements: [requirement], documents: [], manualDocumentIDs: [requirement.id: deletedDocumentID], now: now)[0]
        XCTAssertEqual(decision.state, .missing)
        XCTAssertNil(decision.documentID)
        XCTAssertFalse(decision.isManual)
    }

    func testCustomDocumentTypeIdentifierCanSatisfyRequirement() {
        let requirement = CollectionRequirementSnapshot(id: UUID(), acceptedTypes: [], isMandatory: true, verificationStatus: .verifiedByUser, expirationRelevant: false, acceptedTypeIdentifiers: ["custom:proof-of-enrollment"])
        let document = CollectionDocumentSnapshot(id: UUID(), documentType: nil, documentTypeIdentifier: "custom:proof-of-enrollment", confidence: 0.9, needsReview: false, isUnclassified: false, importedAt: now, expiresAt: nil)
        let decision = matcher.reconcile(requirements: [requirement], documents: [document], now: now)[0]
        XCTAssertEqual(decision.state, .matched)
        XCTAssertEqual(decision.documentID, document.id)
    }

    func testAutomaticMatchingDoesNotReuseOneDocumentUnlessSourceAllowsIt() {
        let first = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let second = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let document = makeDocument(type: .passport)
        let decisions = matcher.reconcile(requirements: [first, second], documents: [document], now: now)
        XCTAssertEqual(decisions.filter { $0.state == .matched }.count, 1)
        XCTAssertEqual(decisions.filter { $0.state == .missing }.count, 1)

        let reusableFirst = CollectionRequirementSnapshot(id: first.id, acceptedTypes: [.passport], isMandatory: true, verificationStatus: .verifiedByUser, expirationRelevant: false, allowDocumentReuse: true)
        let reusableSecond = CollectionRequirementSnapshot(id: second.id, acceptedTypes: [.passport], isMandatory: true, verificationStatus: .verifiedByUser, expirationRelevant: false, allowDocumentReuse: true)
        let reusable = matcher.reconcile(requirements: [reusableFirst, reusableSecond], documents: [document], now: now)
        XCTAssertEqual(reusable.filter { $0.state == .matched }.count, 2)
    }

    func testUnreadableStoredFileIsNotAutomaticallyMatched() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let document = CollectionDocumentSnapshot(id: UUID(), documentType: .passport, confidence: 0.95, needsReview: false, isUnclassified: false, importedAt: now, expiresAt: nil, isReadable: false)
        let decision = matcher.reconcile(requirements: [requirement], documents: [document], now: now)[0]
        XCTAssertEqual(decision.state, .missing)
        XCTAssertNil(decision.documentID)
    }

    func testExpiryWithinThirtyDaysIsPotentiallyExpired() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser, expirationRelevant: true)
        let document = makeDocument(type: .passport, expiresAt: now.addingTimeInterval(10 * 24 * 60 * 60))

        let decision = matcher.reconcile(requirements: [requirement], documents: [document], now: now)[0]

        XCTAssertEqual(decision.state, .potentiallyExpired)
    }

    func testPastExpiryIsPotentiallyExpired() {
        let requirement = makeRequirement(types: [.insurancePolicy], verification: .verifiedByUser, expirationRelevant: true)
        let document = makeDocument(type: .insurancePolicy, expiresAt: now.addingTimeInterval(-1))

        XCTAssertEqual(matcher.reconcile(requirements: [requirement], documents: [document], now: now)[0].state, .potentiallyExpired)
    }

    func testCurrentSuitableDocumentWinsOverAnotherExpiredCopy() {
        let requirement = makeRequirement(types: [.passport], verification: .verifiedByUser, expirationRelevant: true)
        let expired = makeDocument(type: .passport, confidence: 0.99, expiresAt: now.addingTimeInterval(-10))
        let current = makeDocument(type: .passport, confidence: 0.80, expiresAt: now.addingTimeInterval(200 * 24 * 60 * 60))

        let decision = matcher.reconcile(requirements: [requirement], documents: [expired, current], now: now)[0]

        XCTAssertEqual(decision.state, .matched)
        XCTAssertEqual(decision.documentID, current.id)
    }

    func testMissingExpiryDateRequiresVerificationOnlyWhenRelevant() {
        let relevant = makeRequirement(types: [.passport], verification: .verifiedByUser, expirationRelevant: true)
        let irrelevant = makeRequirement(types: [.passport], verification: .verifiedByUser, expirationRelevant: false)
        let document = makeDocument(type: .passport)

        XCTAssertEqual(matcher.reconcile(requirements: [relevant], documents: [document], now: now)[0].state, .needsVerification)
        XCTAssertEqual(matcher.reconcile(requirements: [irrelevant], documents: [document], now: now)[0].state, .matched)
    }

    func testProgressCountsOnlyMatchedMandatoryRequirements() {
        let matched = makeRequirement(types: [.passport], verification: .verifiedByUser)
        let missing = makeRequirement(types: [.panCard], verification: .verifiedByUser)
        let optional = makeRequirement(types: [.resume], mandatory: false, verification: .verifiedByUser)
        let decisions = [
            CollectionMatchDecision(requirementID: matched.id, documentID: UUID(), state: .matched, confidence: 0.9, expiresAt: nil, isManual: false),
            CollectionMatchDecision(requirementID: missing.id, documentID: nil, state: .missing, confidence: 0, expiresAt: nil, isManual: false),
            CollectionMatchDecision(requirementID: optional.id, documentID: nil, state: .missing, confidence: 0, expiresAt: nil, isManual: false)
        ]

        let progress = matcher.progress(requirements: [matched, missing, optional], decisions: decisions)

        XCTAssertEqual(progress.verifiedMandatoryCount, 1)
        XCTAssertEqual(progress.mandatoryCount, 2)
        XCTAssertEqual(progress.fraction, 0.5)
        XCTAssertFalse(progress.isVerifiedComplete)
    }

    func testEmptyMandatorySetIsNotReportedComplete() {
        let progress = matcher.progress(requirements: [], decisions: [])
        XCTAssertEqual(progress.fraction, 0)
        XCTAssertFalse(progress.isVerifiedComplete)
    }

    func testExpiryDateParserAcceptsExplicitDateFormatsAndRejectsMonthOnly() {
        XCTAssertNotNil(CollectionMatcher.parseExpiryDate("2030-02-17"))
        XCTAssertNotNil(CollectionMatcher.parseExpiryDate("17/02/2030"))
        XCTAssertNil(CollectionMatcher.parseExpiryDate("February 2030"))
    }

    func testPassportAddressAndIdentityMayReuseAadhaarWhenRulesPermit() {
        let address = makeRequirement(types: [.aadhaarCard], verification: .officialTemplate)
        let identity = makeRequirement(types: [.aadhaarCard], mandatory: false, verification: .officialTemplate)
        let document = makeDocument(type: .aadhaarCard)
        let reusableAddress = CollectionRequirementSnapshot(id: address.id, acceptedTypes: address.acceptedTypes, isMandatory: true, verificationStatus: .officialTemplate, expirationRelevant: false, allowDocumentReuse: true)
        let reusableIdentity = CollectionRequirementSnapshot(id: identity.id, acceptedTypes: identity.acceptedTypes, isMandatory: false, verificationStatus: .officialTemplate, expirationRelevant: false, allowDocumentReuse: true)

        let decisions = matcher.reconcile(requirements: [reusableAddress, reusableIdentity], documents: [document], now: now)

        XCTAssertEqual(decisions.map(\.state), [.matched, .matched])
        XCTAssertEqual(decisions.map(\.documentID), [document.id, document.id])
    }

    func testClass10PassingCertificateIsDistinctFromGenericMarksheet() {
        let requirement = makeRequirement(types: [.class10PassingCertificate], verification: .officialTemplate)
        let genericMarksheet = makeDocument(type: .marksheet)
        let qualifyingCertificate = makeDocument(type: .class10PassingCertificate)

        let wrong = matcher.reconcile(requirements: [requirement], documents: [genericMarksheet], now: now)[0]
        let correct = matcher.reconcile(requirements: [requirement], documents: [qualifyingCertificate], now: now)[0]

        XCTAssertEqual(wrong.state, .missing)
        XCTAssertNil(wrong.documentID)
        XCTAssertEqual(correct.state, .matched)
    }

    func testUnrelatedGovernmentCertificatesAreNotPassportRequirements() {
        let requirement = makeRequirement(types: [.birthCertificate], verification: .officialTemplate)
        let unrelated = makeDocument(type: .domicileCertificate)
        let decision = matcher.reconcile(requirements: [requirement], documents: [unrelated], now: now)[0]
        XCTAssertEqual(decision.state, .missing)
        XCTAssertNil(decision.documentID)
    }

    private func makeRequirement(types: Set<DocumentType>, mandatory: Bool = true, verification: RequirementVerificationStatus = .unverified, expirationRelevant: Bool = false) -> CollectionRequirementSnapshot {
        CollectionRequirementSnapshot(id: UUID(), acceptedTypes: types, isMandatory: mandatory, verificationStatus: verification, expirationRelevant: expirationRelevant)
    }

    private func makeDocument(type: DocumentType?, confidence: Double = 0.94, needsReview: Bool = false, isUnclassified: Bool = false, expiresAt: Date? = nil) -> CollectionDocumentSnapshot {
        CollectionDocumentSnapshot(id: UUID(), documentType: type, confidence: confidence, needsReview: needsReview, isUnclassified: isUnclassified, importedAt: now, expiresAt: expiresAt)
    }
}
