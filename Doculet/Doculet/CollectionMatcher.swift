import Foundation

enum RequirementVerificationStatus: String, CaseIterable, Codable, Identifiable, Sendable {
    case unverified
    case verifiedByUser
    case officialTemplate

    var id: String { rawValue }
    var title: String {
        switch self {
        case .unverified: "Needs source check"
        case .verifiedByUser: "Checked by you"
        case .officialTemplate: "Official local template"
        }
    }
}

enum CollectionRequirementState: String, CaseIterable, Codable, Identifiable, Sendable {
    case matched
    case missing
    case needsVerification
    case potentiallyExpired

    var id: String { rawValue }
    var title: String {
        switch self {
        case .matched: "Matched"
        case .missing: "Missing"
        case .needsVerification: "Needs Verification"
        case .potentiallyExpired: "Potentially Expired"
        }
    }
}

struct CollectionRequirementSnapshot: Sendable {
    let id: UUID
    let acceptedTypes: Set<DocumentType>
    let isMandatory: Bool
    let verificationStatus: RequirementVerificationStatus
    let expirationRelevant: Bool
    let acceptedTypeIdentifiers: Set<String>
    let allowDocumentReuse: Bool

    init(id: UUID, acceptedTypes: Set<DocumentType>, isMandatory: Bool, verificationStatus: RequirementVerificationStatus, expirationRelevant: Bool, acceptedTypeIdentifiers: Set<String> = [], allowDocumentReuse: Bool = false) {
        self.id = id
        self.acceptedTypes = acceptedTypes
        self.isMandatory = isMandatory
        self.verificationStatus = verificationStatus
        self.expirationRelevant = expirationRelevant
        self.acceptedTypeIdentifiers = acceptedTypeIdentifiers
        self.allowDocumentReuse = allowDocumentReuse
    }
}

struct CollectionDocumentSnapshot: Sendable {
    let id: UUID
    let documentType: DocumentType?
    let documentTypeIdentifier: String?
    let confidence: Double
    let needsReview: Bool
    let isUnclassified: Bool
    let importedAt: Date
    let expiresAt: Date?
    let isReadable: Bool

    init(id: UUID, documentType: DocumentType?, documentTypeIdentifier: String? = nil, confidence: Double, needsReview: Bool, isUnclassified: Bool, importedAt: Date, expiresAt: Date?, isReadable: Bool = true) {
        self.id = id
        self.documentType = documentType
        self.documentTypeIdentifier = documentTypeIdentifier
        self.confidence = confidence
        self.needsReview = needsReview
        self.isUnclassified = isUnclassified
        self.importedAt = importedAt
        self.expiresAt = expiresAt
        self.isReadable = isReadable
    }
}

struct CollectionMatchDecision: Equatable, Sendable {
    let requirementID: UUID
    let documentID: UUID?
    let state: CollectionRequirementState
    let confidence: Double
    let expiresAt: Date?
    let isManual: Bool
}

struct CollectionProgress: Equatable, Sendable {
    let verifiedMandatoryCount: Int
    let mandatoryCount: Int

    var fraction: Double {
        guard mandatoryCount > 0 else { return 0 }
        return Double(verifiedMandatoryCount) / Double(mandatoryCount)
    }

    var isVerifiedComplete: Bool {
        mandatoryCount > 0 && verifiedMandatoryCount == mandatoryCount
    }
}

struct CollectionMatcher: Sendable {
    let minimumConfidence: Double
    let expiryWarningInterval: TimeInterval

    init(minimumConfidence: Double = 0.62, expiryWarningDays: Double = 30) {
        self.minimumConfidence = minimumConfidence
        self.expiryWarningInterval = expiryWarningDays * 24 * 60 * 60
    }

    func reconcile(
        requirements: [CollectionRequirementSnapshot],
        documents: [CollectionDocumentSnapshot],
        manualDocumentIDs: [UUID: UUID] = [:],
        now: Date = .now
    ) -> [CollectionMatchDecision] {
        var assigned = Set<UUID>()
        let explicitlyReserved = Set(manualDocumentIDs.values)
        var decisions: [UUID: CollectionMatchDecision] = [:]
        for requirement in requirements {
            let manualID = manualDocumentIDs[requirement.id]
            if let manualID, assigned.contains(manualID), !requirement.allowDocumentReuse {
                decisions[requirement.id] = decision(requirement, documents.first(where: { $0.id == manualID }), .needsVerification, 0, nil, manual: true)
                continue
            }
            let available = documents.filter { document in
                requirement.allowDocumentReuse || (!assigned.contains(document.id) && (manualID == document.id || !explicitlyReserved.contains(document.id)))
            }
            let result = decide(for: requirement, documents: available, manualDocumentID: manualID, now: now)
            decisions[requirement.id] = result
            if let documentID = result.documentID, !requirement.allowDocumentReuse, result.state != .missing {
                assigned.insert(documentID)
            }
        }
        return requirements.compactMap { decisions[$0.id] }
    }

    func progress(requirements: [CollectionRequirementSnapshot], decisions: [CollectionMatchDecision]) -> CollectionProgress {
        let required = requirements.filter(\.isMandatory)
        let verifiedRequirementIDs = Set(requirements.filter { $0.verificationStatus == .verifiedByUser }.map(\.id))
        let matchedIDs = Set(decisions.filter { $0.state == .matched && verifiedRequirementIDs.contains($0.requirementID) }.map(\.requirementID))
        return CollectionProgress(verifiedMandatoryCount: required.filter { matchedIDs.contains($0.id) }.count, mandatoryCount: required.count)
    }

    static func parseExpiryDate(_ value: String?) -> Date? {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let input = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: input) { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.isLenient = false
        for format in ["yyyy-MM-dd", "yyyy/MM/dd", "dd/MM/yyyy", "dd-MM-yyyy", "MMMM d, yyyy", "MMMM dd, yyyy"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: input) { return date }
        }
        return nil
    }

    private func decide(for requirement: CollectionRequirementSnapshot, documents: [CollectionDocumentSnapshot], manualDocumentID: UUID?, now: Date) -> CollectionMatchDecision {
        if let manualDocumentID {
            guard let document = documents.first(where: { $0.id == manualDocumentID }) else {
                return decision(requirement, nil, .missing, 0, nil, manual: false)
            }
            guard matches(document, requirement: requirement), isConfident(document) else {
                return decision(requirement, document, .needsVerification, document.confidence, document.expiresAt, manual: true)
            }
            return stateForSuitable(document, requirement: requirement, manual: true, now: now)
        }

        let typed = documents.filter { document in
            document.isReadable && matches(document, requirement: requirement)
        }
        let confident = typed.filter(isConfident).sorted {
            if $0.confidence == $1.confidence { return $0.importedAt > $1.importedAt }
            return $0.confidence > $1.confidence
        }
        if requirement.expirationRelevant {
            let cutoff = now.addingTimeInterval(expiryWarningInterval)
            if let current = confident.first(where: { ($0.expiresAt ?? Date.distantPast) > cutoff }) {
                return stateForSuitable(current, requirement: requirement, manual: false, now: now)
            }
            if let expiring = confident.first(where: { guard let expiry = $0.expiresAt else { return false }; return expiry <= cutoff }) {
                return stateForSuitable(expiring, requirement: requirement, manual: false, now: now)
            }
            if let unknownExpiry = confident.first {
                return decision(requirement, unknownExpiry, .needsVerification, unknownExpiry.confidence, nil, manual: false)
            }
        } else if let candidate = confident.first {
            return stateForSuitable(candidate, requirement: requirement, manual: false, now: now)
        }
        if let uncertain = typed.sorted(by: { $0.importedAt > $1.importedAt }).first {
            return decision(requirement, uncertain, .needsVerification, uncertain.confidence, uncertain.expiresAt, manual: false)
        }
        return decision(requirement, nil, .missing, 0, nil, manual: false)
    }

    private func stateForSuitable(_ document: CollectionDocumentSnapshot, requirement: CollectionRequirementSnapshot, manual: Bool, now: Date) -> CollectionMatchDecision {
        if requirement.expirationRelevant {
            guard let expiry = document.expiresAt else {
                return decision(requirement, document, .needsVerification, document.confidence, nil, manual: manual)
            }
            if expiry <= now.addingTimeInterval(expiryWarningInterval) {
                return decision(requirement, document, .potentiallyExpired, document.confidence, expiry, manual: manual)
            }
        }
        let state: CollectionRequirementState = requirement.verificationStatus == .unverified ? .needsVerification : .matched
        return decision(requirement, document, state, document.confidence, document.expiresAt, manual: manual)
    }

    private func isConfident(_ document: CollectionDocumentSnapshot) -> Bool {
        document.isReadable && !document.isUnclassified && !document.needsReview && (document.documentType != nil || document.documentTypeIdentifier != nil) && document.confidence >= minimumConfidence
    }

    private func matches(_ document: CollectionDocumentSnapshot, requirement: CollectionRequirementSnapshot) -> Bool {
        if !requirement.acceptedTypeIdentifiers.isEmpty {
            guard let identifier = document.documentTypeIdentifier ?? document.documentType?.rawValue else { return false }
            return requirement.acceptedTypeIdentifiers.contains(identifier)
        }
        guard let type = document.documentType else { return false }
        return requirement.acceptedTypes.contains(type)
    }

    private func decision(_ requirement: CollectionRequirementSnapshot, _ document: CollectionDocumentSnapshot?, _ state: CollectionRequirementState, _ confidence: Double, _ expiresAt: Date?, manual: Bool) -> CollectionMatchDecision {
        CollectionMatchDecision(requirementID: requirement.id, documentID: document?.id, state: state, confidence: confidence, expiresAt: expiresAt, isManual: manual)
    }
}
