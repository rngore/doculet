import Foundation

nonisolated enum DocumentCategory: String, CaseIterable, Codable, Hashable, Sendable {
    case identity, government, finance, employment, education, health, insurance, household, legal, property, travel, tax, other

    var displayName: String {
        switch self {
        case .identity: "Identity"
        case .government: "Government"
        case .finance: "Finance"
        case .employment: "Employment"
        case .education: "Education"
        case .health: "Health"
        case .insurance: "Insurance"
        case .household: "Household"
        case .legal: "Legal"
        case .property: "Property"
        case .travel: "Travel"
        case .tax: "Tax"
        case .other: "Other"
        }
    }
}

nonisolated enum DocumentType: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case aadhaarCard, panCard, passport, voterID, drivingLicence, birthCertificate
    case bankStatement, salarySlip, resume, offerLetter, degreeCertificate, marksheet
    case medicalPrescription, medicalReport, insurancePolicy, utilityBill, rentalAgreement, taxDocument
    case domicileCertificate, incomeCertificate, casteCertificate, residenceCertificate, ewsCertificate
    case rationCard, marriageCertificate, deathCertificate, characterCertificate, governmentCertificate
    case bonafideCertificate, transferCertificate, migrationCertificate, schoolLeavingCertificate
    case class10PassingCertificate, class12PassingCertificate
    case diplomaCertificate, admissionLetter, appointmentLetter, experienceCertificate, relievingLetter, employeeID
    case passbook, taxReturn, form16, loanStatement, financialCertificate
    case diagnosticReport, dischargeSummary, healthInsuranceDocument, claimForm, premiumReceipt, coverageCertificate
    case propertyDocuments, ownershipCertificate, visa, travelInsurance, flightTicket, accommodationBooking

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .aadhaarCard: "Aadhaar Card"
        case .panCard: "PAN Card"
        case .passport: "Passport"
        case .voterID: "Voter ID"
        case .drivingLicence: "Driving Licence"
        case .birthCertificate: "Birth Certificate"
        case .bankStatement: "Bank Statement"
        case .salarySlip: "Salary Slip"
        case .resume: "Resume"
        case .offerLetter: "Offer Letter"
        case .degreeCertificate: "Degree Certificate"
        case .marksheet: "Marksheet"
        case .medicalPrescription: "Medical Prescription"
        case .medicalReport: "Medical Report"
        case .insurancePolicy: "Insurance Policy"
        case .utilityBill: "Utility Bill"
        case .rentalAgreement: "Rental Agreement"
        case .taxDocument: "Tax Document"
        case .domicileCertificate: "Domicile Certificate"
        case .incomeCertificate: "Income Certificate"
        case .casteCertificate: "Caste Certificate"
        case .residenceCertificate: "Residence Certificate"
        case .ewsCertificate: "EWS Certificate"
        case .rationCard: "Ration Card"
        case .marriageCertificate: "Marriage Certificate"
        case .deathCertificate: "Death Certificate"
        case .characterCertificate: "Character Certificate"
        case .governmentCertificate: "Government Certificate"
        case .bonafideCertificate: "Bonafide Certificate"
        case .transferCertificate: "Transfer Certificate"
        case .migrationCertificate: "Migration Certificate"
        case .schoolLeavingCertificate: "School Leaving Certificate"
        case .class10PassingCertificate: "Class 10 Passing Certificate"
        case .class12PassingCertificate: "Class 12 Passing Certificate"
        case .diplomaCertificate: "Diploma Certificate"
        case .admissionLetter: "Admission Letter"
        case .appointmentLetter: "Appointment Letter"
        case .experienceCertificate: "Experience Certificate"
        case .relievingLetter: "Relieving Letter"
        case .employeeID: "Employee ID"
        case .passbook: "Bank Passbook"
        case .taxReturn: "Tax Return"
        case .form16: "Form 16"
        case .loanStatement: "Loan Statement"
        case .financialCertificate: "Financial Certificate"
        case .diagnosticReport: "Diagnostic Report"
        case .dischargeSummary: "Discharge Summary"
        case .healthInsuranceDocument: "Health Insurance Document"
        case .claimForm: "Insurance Claim Form"
        case .premiumReceipt: "Premium Receipt"
        case .coverageCertificate: "Coverage Certificate"
        case .propertyDocuments: "Property Documents"
        case .ownershipCertificate: "Ownership Certificate"
        case .visa: "Visa"
        case .travelInsurance: "Travel Insurance"
        case .flightTicket: "Flight Ticket"
        case .accommodationBooking: "Accommodation Booking"
        }
    }

    var filenameToken: String {
        switch self {
        case .aadhaarCard: "Aadhaar_Card"
        case .panCard: "PAN_Card"
        case .passport: "Passport"
        case .voterID: "Voter_ID"
        case .drivingLicence: "Driving_Licence"
        case .birthCertificate: "Birth_Certificate"
        case .bankStatement: "Bank_Statement"
        case .salarySlip: "Salary_Slip"
        case .resume: "Resume"
        case .offerLetter: "Offer_Letter"
        case .degreeCertificate: "Degree_Certificate"
        case .marksheet: "Marksheet"
        case .medicalPrescription: "Medical_Prescription"
        case .medicalReport: "Medical_Report"
        case .insurancePolicy: "Insurance_Policy"
        case .utilityBill: "Utility_Bill"
        case .rentalAgreement: "Rental_Agreement"
        case .taxDocument: "Tax_Document"
        case .domicileCertificate: "Domicile_Certificate"
        case .incomeCertificate: "Income_Certificate"
        case .casteCertificate: "Caste_Certificate"
        case .residenceCertificate: "Residence_Certificate"
        case .ewsCertificate: "EWS_Certificate"
        case .rationCard: "Ration_Card"
        case .marriageCertificate: "Marriage_Certificate"
        case .deathCertificate: "Death_Certificate"
        case .characterCertificate: "Character_Certificate"
        case .governmentCertificate: "Government_Certificate"
        case .bonafideCertificate: "Bonafide_Certificate"
        case .transferCertificate: "Transfer_Certificate"
        case .migrationCertificate: "Migration_Certificate"
        case .schoolLeavingCertificate: "School_Leaving_Certificate"
        case .class10PassingCertificate: "Class_10_Passing_Certificate"
        case .class12PassingCertificate: "Class_12_Passing_Certificate"
        case .diplomaCertificate: "Diploma_Certificate"
        case .admissionLetter: "Admission_Letter"
        case .appointmentLetter: "Appointment_Letter"
        case .experienceCertificate: "Experience_Certificate"
        case .relievingLetter: "Relieving_Letter"
        case .employeeID: "Employee_ID"
        case .passbook: "Bank_Passbook"
        case .taxReturn: "Tax_Return"
        case .form16: "Form_16"
        case .loanStatement: "Loan_Statement"
        case .financialCertificate: "Financial_Certificate"
        case .diagnosticReport: "Diagnostic_Report"
        case .dischargeSummary: "Discharge_Summary"
        case .healthInsuranceDocument: "Health_Insurance_Document"
        case .claimForm: "Insurance_Claim_Form"
        case .premiumReceipt: "Premium_Receipt"
        case .coverageCertificate: "Coverage_Certificate"
        case .propertyDocuments: "Property_Documents"
        case .ownershipCertificate: "Ownership_Certificate"
        case .visa: "Visa"
        case .travelInsurance: "Travel_Insurance"
        case .flightTicket: "Flight_Ticket"
        case .accommodationBooking: "Accommodation_Booking"
        }
    }

    var category: DocumentCategory {
        switch self {
        case .aadhaarCard, .panCard, .passport, .voterID, .drivingLicence: .identity
        case .birthCertificate, .domicileCertificate, .incomeCertificate, .casteCertificate, .residenceCertificate,
             .ewsCertificate, .rationCard, .marriageCertificate, .deathCertificate, .characterCertificate, .governmentCertificate: .government
        case .bankStatement, .passbook, .financialCertificate, .loanStatement: .finance
        case .salarySlip, .resume, .offerLetter, .appointmentLetter, .experienceCertificate, .relievingLetter, .employeeID: .employment
        case .degreeCertificate, .marksheet, .bonafideCertificate, .transferCertificate, .migrationCertificate,
             .schoolLeavingCertificate, .class10PassingCertificate, .class12PassingCertificate, .diplomaCertificate, .admissionLetter: .education
        case .medicalPrescription, .medicalReport, .diagnosticReport, .dischargeSummary: .health
        case .insurancePolicy, .claimForm, .premiumReceipt, .coverageCertificate, .healthInsuranceDocument, .travelInsurance: .insurance
        case .utilityBill: .household
        case .rentalAgreement, .propertyDocuments, .ownershipCertificate: .property
        case .visa, .flightTicket, .accommodationBooking: .travel
        case .taxDocument, .taxReturn, .form16: .tax
        }
    }
}

nonisolated struct ExtractedDocumentMetadata: Codable, Equatable, Sendable {
    var documentNumber: String? = nil
    var personName: String? = nil
    var organization: String? = nil
    var documentDate: String? = nil
    var amount: String? = nil
    var assessmentYear: String? = nil
    var expiryDate: String? = nil

    var hasClassificationSignals: Bool {
        documentDate != nil || amount != nil || organization != nil
    }

    var jsonString: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self), let value = String(data: data, encoding: .utf8) else { return "{}" }
        return value
    }

    static func decode(_ json: String) -> ExtractedDocumentMetadata {
        guard let data = json.data(using: .utf8), let result = try? JSONDecoder().decode(Self.self, from: data) else { return .init() }
        return result
    }
}

nonisolated struct DocumentClassificationRule: Equatable, Sendable {
    let type: DocumentType
    let primaryPatterns: [String]
    let contextGroups: [[String]]
    let identifierPatterns: [String]

    init(type: DocumentType, primaryPatterns: [String], contextGroups: [[String]], identifierPatterns: [String] = []) {
        self.type = type
        self.primaryPatterns = primaryPatterns
        self.contextGroups = contextGroups
        self.identifierPatterns = identifierPatterns
    }
}

nonisolated struct DocumentClassification: Equatable, Sendable {
    let documentType: DocumentType?
    let typeIdentifier: String?
    let displayName: String?
    let confidence: Double
    let needsReview: Bool
    let category: DocumentCategory?
    let categoryRaw: String?
}

nonisolated struct TaxonomyTypeDefinition: Equatable, Hashable, Sendable, Identifiable {
    let id: String
    let displayName: String
    let categoryRaw: String
    let categoryDisplayName: String
    let aliases: [String]

    init(id: String, displayName: String, categoryRaw: String, categoryDisplayName: String? = nil, aliases: [String] = []) {
        self.id = id
        self.displayName = displayName
        self.categoryRaw = categoryRaw
        self.categoryDisplayName = categoryDisplayName ?? DocumentCategory(rawValue: categoryRaw)?.displayName ?? categoryRaw
        self.aliases = aliases
    }
}

nonisolated struct DocumentClassificationEngine: Sendable {
    let rules: [DocumentClassificationRule]
    let confidenceThreshold: Double

    init(rules: [DocumentClassificationRule] = Self.defaultRules, confidenceThreshold: Double = 0.62) {
        self.rules = rules
        self.confidenceThreshold = confidenceThreshold
    }

    func classify(text: String, metadata: ExtractedDocumentMetadata = .init(), customTypes: [TaxonomyTypeDefinition] = []) -> DocumentClassification {
        let normalized = Self.normalize(text)
        guard !normalized.isEmpty else {
            return DocumentClassification(documentType: nil, typeIdentifier: nil, displayName: nil, confidence: 0, needsReview: true, category: nil, categoryRaw: nil)
        }

        let scored = rules.map { rule -> (DocumentClassificationRule, Double, Int, Int) in
            let primaryHits = rule.primaryPatterns.filter { Self.matches($0, in: normalized) }.count
            let contextHits = rule.contextGroups.filter { group in group.contains { Self.matches($0, in: normalized) } }.count
            let identifierHit = rule.identifierPatterns.contains { Self.matches($0, in: normalized) }

            var score = primaryHits > 0 ? 0.40 + Double(min(max(primaryHits - 1, 0), 2)) * 0.06 : 0
            score += Double(min(contextHits, 2)) * 0.14
            if identifierHit { score += 0.08 }
            if metadata.hasClassificationSignals { score += 0.04 }
            return (rule, min(score, 0.99), primaryHits, contextHits)
        }
        .filter { $0.2 > 0 }
        .sorted { $0.1 > $1.1 }

        let customScored = customTypes.compactMap { type -> (TaxonomyTypeDefinition, Double, Int, Int)? in
            let patterns = ([type.displayName] + type.aliases).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                .map { "(?i)\\b" + NSRegularExpression.escapedPattern(for: Self.normalize($0)).replacingOccurrences(of: "\\ ", with: "\\s+") + "\\b" }
            let hits = patterns.filter { Self.matches($0, in: normalized) }.count
            guard hits > 0 else { return nil }
            let contextGroups = [
                [#"\bcertificate\b"#, #"\bcard\b"#, #"\bid(?:entity)?\b"#, #"\bstatement\b"#, #"\bagreement\b"#, #"\breport\b"#, #"\bletter\b"#, #"\bissued\b"#],
                [#"\bissued by\b"#, #"\bauthority\b"#, #"\bregistration number\b"#, #"\bdate\b"#, #"\bvalid until\b"#, #"\bholder\b"#, #"\bapplicant\b"#]
            ]
            let contextHits = contextGroups.filter { $0.contains { Self.matches($0, in: normalized) } }.count
            let score = min(0.42 + Double(min(hits - 1, 2)) * 0.10 + Double(contextHits) * 0.18, 0.94)
            return (type, score, hits, contextHits)
        }.sorted { $0.1 > $1.1 }

        let builtInCandidate = scored.first.map { (id: $0.0.type.rawValue, name: $0.0.type.displayName, score: $0.1, primaryHits: $0.2, contextHits: $0.3, builtIn: Optional($0.0.type), category: $0.0.type.category.rawValue) }
        let customCandidate = customScored.first.map { (id: $0.0.id, name: $0.0.displayName, score: $0.1, primaryHits: $0.2, contextHits: $0.3, builtIn: Optional<DocumentType>.none, category: $0.0.categoryRaw) }
        let candidates = [builtInCandidate, customCandidate].compactMap { $0 }.sorted { $0.score > $1.score }

        guard let best = candidates.first else {
            return DocumentClassification(documentType: nil, typeIdentifier: nil, displayName: nil, confidence: 0, needsReview: true, category: nil, categoryRaw: nil)
        }
        let closeCandidates = candidates.dropFirst().first.map { best.score - $0.score < 0.10 } ?? false
        let permanentResidentAlias = Self.matches(#"\bpermanent resident certificate\b"#, in: normalized)
            && !Self.matches(#"\b(?:domicile|residence) certificate\b"#, in: normalized)
        let ambiguous = closeCandidates || permanentResidentAlias
        let evidenceIsSufficient = best.primaryHits > 0 && best.contextHits > 0
        let accepted = evidenceIsSufficient && best.score >= confidenceThreshold && !ambiguous
        let category = DocumentCategory(rawValue: best.category)
        return DocumentClassification(
            documentType: accepted ? best.builtIn : nil,
            typeIdentifier: accepted ? best.id : nil,
            displayName: accepted ? best.name : nil,
            confidence: best.score,
            needsReview: !accepted,
            category: accepted ? category : nil,
            categoryRaw: accepted ? best.category : nil
        )
    }

    static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_IN"))
        let allowed = CharacterSet.letters.union(.decimalDigits).union(.whitespacesAndNewlines).union(CharacterSet(charactersIn: "/.-"))
        let cleaned = String(String.UnicodeScalarView(folded.unicodeScalars.map { allowed.contains($0) ? $0 : " " }))
        let compactedLines = cleaned.components(separatedBy: .newlines).map {
            replace("[ \\t]+", with: " ", in: $0).trimmingCharacters(in: .whitespaces)
        }
        return compactedLines.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    private static func matches(_ pattern: String, in text: String) -> Bool {
        guard let expression = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return false }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return expression.firstMatch(in: text, range: range) != nil
    }

    private static func replace(_ pattern: String, with replacement: String, in text: String) -> String {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return text }
        return expression.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text), withTemplate: replacement)
    }

    static let defaultRules: [DocumentClassificationRule] = [
        .init(type: .aadhaarCard, primaryPatterns: [#"\baadhaar(?: card)?\b"#, #"\buidai\b"#, #"\bunique identification authority of india\b"#], contextGroups: [[#"\bgovernment of india\b"#, #"\baadhaar number\b"#, #"\buidai\b"#], [#"\bdate of birth\b"#, #"\bgender\b"#, #"\baddress\b"#]], identifierPatterns: [#"\b\d{4}[ -]?\d{4}[ -]?\d{4}\b"#]),
        .init(type: .panCard, primaryPatterns: [#"\bpan card\b"#, #"\bpermanent account number\b"#], contextGroups: [[#"\bincome tax department\b"#, #"\bgovernment of india\b"#], [#"\bdate of birth\b"#, #"\bfather'?s name\b"#, #"\bsignature\b"#]], identifierPatterns: [#"\b[A-Z]{5}\d{4}[A-Z]\b"#]),
        .init(type: .passport, primaryPatterns: [#"\bpassport\b"#, #"\bpassport no\b"#], contextGroups: [[#"\bpassport office\b"#, #"\bministry of external affairs\b"#], [#"\bdate of issue\b"#, #"\bplace of birth\b"#, #"\bnationality\b"#]], identifierPatterns: [#"\b[A-Z]\d{7}\b"#]),
        .init(type: .voterID, primaryPatterns: [#"\bvoter id\b"#, #"\belector photo identity card\b"#, #"\bepic\b"#], contextGroups: [[#"\belection commission\b"#, #"\belectoral registration officer\b"#], [#"\bconstituency\b"#, #"\bvoter name\b"#, #"\bdate of birth\b"#]], identifierPatterns: [#"\b[A-Z]{3}\d{7}\b"#]),
        .init(type: .drivingLicence, primaryPatterns: [#"\bdriving licence\b"#, #"\bdriving license\b"#, #"\bdriver'?s license\b"#], contextGroups: [[#"\btransport department\b"#, #"\bmotor vehicles department\b"#, #"\blicence no\b"#, #"\blicense no\b"#], [#"\bclass of vehicle\b"#, #"\bdate of issue\b"#, #"\bvalidity\b"#]], identifierPatterns: [#"\b(?:licen[cs]e|dl)\s*(?:no|number)?\s*[:\x23-]?\s*([A-Z0-9/-]{8,20})\b"#]),
        .init(type: .birthCertificate, primaryPatterns: [#"\bbirth certificate\b"#, #"\bcertificate of birth\b"#], contextGroups: [[#"\bregistrar of births\b"#, #"\bdate of registration\b"#, #"\bregistration number\b"#], [#"\bdate of birth\b"#, #"\bplace of birth\b"#, #"\bparent'?s name\b"#]]),
        .init(type: .bankStatement, primaryPatterns: [#"\bbank statement\b"#, #"\baccount statement\b"#, #"\bstatement of account\b"#], contextGroups: [[#"\bopening balance\b"#, #"\bclosing balance\b"#, #"\btransaction details\b"#, #"\bdebit\b"#, #"\bcredit\b"#], [#"\baccount number\b"#, #"\bstatement period\b"#, #"\bifsc\b"#, #"\bbranch\b"#]], identifierPatterns: [#"\bifsc\s*(?:code)?\s*[:#-]?\s*[A-Z]{4}0[A-Z0-9]{6}\b"#]),
        .init(type: .salarySlip, primaryPatterns: [#"\bsalary slip\b"#, #"\bsalary statement\b"#, #"\bpayslip\b"#, #"\bpay slip\b"#], contextGroups: [[#"\bemployee id\b"#, #"\bemployee name\b"#, #"\bdepartment\b"#], [#"\bgross earnings\b"#, #"\bdeductions\b"#, #"\bnet pay\b"#, #"\bnet salary\b"#]]),
        .init(type: .resume, primaryPatterns: [#"\bresume\b"#, #"\bcurriculum vitae\b"#, #"\bcv\b"#], contextGroups: [[#"\bprofessional experience\b"#, #"\bwork experience\b"#, #"\bemployment history\b"#], [#"\beducation\b"#, #"\bskills\b"#, #"\bqualifications\b"#]]),
        .init(type: .offerLetter, primaryPatterns: [#"\boffer letter\b"#, #"\boffer of employment\b"#, #"\blemployment offer\b"#], contextGroups: [[#"\bposition\b"#, #"\bjob title\b"#, #"\breporting to\b"#], [#"\bcompensation\b"#, #"\bjoining date\b"#, #"\bterms of employment\b"#]]),
        .init(type: .degreeCertificate, primaryPatterns: [#"\bdegree certificate\b"#, #"\bdegree has been awarded\b"#, #"\bconferred the degree\b"#], contextGroups: [[#"\buniversity\b"#, #"\bawarded by\b"#, #"\bgraduated\b"#], [#"\bbachelor of\b"#, #"\bmaster of\b"#, #"\bdegree of\b"#, #"\bclass of\b"#]]),
        .init(type: .marksheet, primaryPatterns: [#"\bmarksheet\b"#, #"\bmark sheet\b"#, #"\bstatement of marks\b"#, #"\bgrade sheet\b"#], contextGroups: [[#"\bsubject\b"#, #"\bmarks obtained\b"#, #"\btotal marks\b"#], [#"\bsemester\b"#, #"\bexamination\b"#, #"\bresult\b"#, #"\bgrade\b"#]]),
        .init(type: .class10PassingCertificate, primaryPatterns: [#"\bclass\s*(?:10|x)\s+(?:pass(?:ing)?\s+)?certificate\b"#, #"\bmatriculation\s+(?:pass(?:ing)?\s+)?certificate\b"#, #"\bsecondary school certificate\b"#], contextGroups: [[#"\bpassed\b"#, #"\bpass certificate\b"#, #"\bqualified\b"#], [#"\bboard of (?:secondary|school) education\b"#, #"\bclass\s*(?:10|x)\b"#, #"\bmatriculation\b"#]]),
        .init(type: .class12PassingCertificate, primaryPatterns: [#"\bclass\s*(?:12|xii)\s+(?:pass(?:ing)?\s+)?certificate\b"#, #"\bhigher secondary (?:pass(?:ing)?\s+)?certificate\b"#, #"\bsenior secondary (?:pass(?:ing)?\s+)?certificate\b"#], contextGroups: [[#"\bpassed\b"#, #"\bpass certificate\b"#, #"\bqualified\b"#], [#"\bclass\s*(?:12|xii)\b"#, #"\bhigher secondary\b"#, #"\bsenior secondary\b"#]]),
        .init(type: .medicalPrescription, primaryPatterns: [#"\bmedical prescription\b"#, #"\bprescription\b"#, #"\brx\b"#], contextGroups: [[#"\bdosage\b"#, #"\btablets?\b"#, #"\bmg\b"#, #"\btake once\b"#], [#"\bprescribed by\b"#, #"\bdoctor\b"#, #"\brefill\b"#, #"\bpatient\b"#]]),
        .init(type: .medicalReport, primaryPatterns: [#"\bmedical report\b"#, #"\blaboratory report\b"#, #"\bdiagnostic report\b"#, #"\btest results\b"#], contextGroups: [[#"\bpatient name\b"#, #"\bspecimen\b"#, #"\bclinical history\b"#], [#"\bresult\b"#, #"\breference range\b"#, #"\bimpression\b"#, #"\bfindings\b"#]]),
        .init(type: .insurancePolicy, primaryPatterns: [#"\binsurance policy\b"#, #"\bpolicy schedule\b"#, #"\bcertificate of insurance\b"#], contextGroups: [[#"\bpolicy number\b"#, #"\bpolicyholder\b"#, #"\binsured person\b"#], [#"\bpremium\b"#, #"\bcoverage\b"#, #"\bsum insured\b"#, #"\bbeneficiary\b"#]]),
        .init(type: .utilityBill, primaryPatterns: [#"\butility bill\b"#, #"\belectricity bill\b"#, #"\bwater bill\b"#, #"\bgas bill\b"#], contextGroups: [[#"\bamount due\b"#, #"\bbill period\b"#, #"\bdue date\b"#], [#"\bservice address\b"#, #"\bconsumer number\b"#, #"\bmeter reading\b"#, #"\bunits consumed\b"#]]),
        .init(type: .rentalAgreement, primaryPatterns: [#"\brental agreement\b"#, #"\blease agreement\b"#, #"\brent deed\b"#], contextGroups: [[#"\blandlord\b"#, #"\blessor\b"#, #"\btenant\b"#, #"\blessee\b"#], [#"\bmonthly rent\b"#, #"\bsecurity deposit\b"#, #"\blease term\b"#, #"\brental period\b"#]]),
        .init(type: .taxDocument, primaryPatterns: [#"\btax document\b"#, #"\bincome tax return\b"#, #"\bform 16\b"#, #"\btax computation\b"#, #"\btds certificate\b"#], contextGroups: [[#"\bassessment year\b"#, #"\bfinancial year\b"#, #"\btaxpayer\b"#], [#"\btaxable income\b"#, #"\btax deducted at source\b"#, #"\bincome tax department\b"#, #"\brefund\b"#]], identifierPatterns: [#"\b[A-Z]{5}\d{4}[A-Z]\b"#]),
        .init(type: .domicileCertificate, primaryPatterns: [#"\bdomicile certificate\b"#, #"\bcertificate of domicile\b"#, #"\bpermanent residence certificate\b"#, #"\bpermanent resident certificate\b"#, #"निवास प्रमाण पत्र"#], contextGroups: [[#"\bdomicile certificate\b"#, #"\bcertificate of domicile\b"#, #"\bresident of\b"#, #"\bdomicile of\b"#, #"\bpermanent resident\b"#], [#"\bdistrict magistrate\b"#, #"\btehsildar\b"#, #"\brevenue department\b"#, #"\bsub.divisional officer\b"#, #"\bgovernment of\b"#]], identifierPatterns: [#"\b(?:certificate|registration) (?:no|number)\b"#]),
        .init(type: .incomeCertificate, primaryPatterns: [#"\bincome certificate\b"#, #"\bcertificate of income\b"#, #"\bannual income certificate\b"#, #"आय प्रमाण पत्र"#], contextGroups: [[#"\bfamily income\b"#, #"\bannual income\b"#, #"\bincome from all sources\b"#], [#"\btehsildar\b"#, #"\brevenue department\b"#, #"\bdistrict magistrate\b"#, #"\bcircle officer\b"#, #"\bgovernment of\b"#]]),
        .init(type: .casteCertificate, primaryPatterns: [#"\bcaste certificate\b"#, #"\bcommunity certificate\b"#, #"\bscheduled caste certificate\b"#, #"\btribe certificate\b"#, #"जाति प्रमाण पत्र"#], contextGroups: [[#"\bbelongs to the\b"#, #"\bcaste/community\b"#, #"\bscheduled caste\b"#, #"\bscheduled tribe\b"#, #"\bother backward class\b"#], [#"\btehsildar\b"#, #"\brevenue department\b"#, #"\bdistrict magistrate\b"#, #"\bgovernment of\b"#]]),
        .init(type: .residenceCertificate, primaryPatterns: [#"\bresidence certificate\b"#, #"\bcertificate of residence\b"#, #"\bpermanent resident certificate\b"#, #"\bpermanent residence certificate\b"#, #"निवास प्रमाण पत्र"#], contextGroups: [[#"\bresidence certificate\b"#, #"\bcertificate of residence\b"#, #"\bresides at\b"#, #"\bproof of residence\b"#, #"\bresident of\b"#, #"\bpermanent resident\b"#], [#"\bmunicipal corporation\b"#, #"\btehsildar\b"#, #"\brevenue department\b"#, #"\bdistrict magistrate\b"#, #"\bgovernment of\b"#]]),
        .init(type: .governmentCertificate, primaryPatterns: [#"\bgovernment[- ]issued certificate\b"#, #"\bofficial government certificate\b"#, #"\bgovernment certificate\b"#], contextGroups: [[#"\bissued by\b"#, #"\bissuing authority\b"#, #"\bgovernment of\b"#], [#"\bcertificate number\b"#, #"\bregistration number\b"#, #"\bdepartment of\b"#]]),
        .init(type: .ewsCertificate, primaryPatterns: [#"\bews certificate\b"#, #"\beconomically weaker sections? certificate\b"#, #"\bincome and asset certificate\b"#], contextGroups: [[#"\beconomically weaker section\b"#, #"\bincome and asset\b"#, #"\bfamily income\b"#], [#"\bcompetent authority\b"#, #"\bgovernment of\b"#, #"\btehsildar\b"#, #"\brevenue department\b"#]]),
        .init(type: .rationCard, primaryPatterns: [#"\bration card\b"#, #"\bpublic distribution system card\b"#], contextGroups: [[#"\bfair price shop\b"#, #"\bhousehold members\b"#, #"\bfood and civil supplies\b"#], [#"\bgovernment of\b"#, #"\bconsumer affairs\b"#, #"\bstate food department\b"#]]),
        .init(type: .marriageCertificate, primaryPatterns: [#"\bmarriage certificate\b"#, #"\bcertificate of marriage\b"#], contextGroups: [[#"\bdate of marriage\b"#, #"\bbride\b"#, #"\bbridegroom\b"#, #"\bspouse\b"#], [#"\bmarriage registrar\b"#, #"\bregistrar of marriages\b"#, #"\bgovernment of\b"#]]),
        .init(type: .deathCertificate, primaryPatterns: [#"\bdeath certificate\b"#, #"\bcertificate of death\b"#], contextGroups: [[#"\bdate of death\b"#, #"\bplace of death\b"#, #"\bdeceased\b"#], [#"\bregistrar of deaths\b"#, #"\bregistrar of births and deaths\b"#, #"\bregistration number\b"#]]),
        .init(type: .characterCertificate, primaryPatterns: [#"\bcharacter certificate\b"#, #"\bconduct certificate\b"#, #"\bpolice clearance certificate\b"#], contextGroups: [[#"\bgood character\b"#, #"\bconduct has been\b"#, #"\bno adverse record\b"#], [#"\bpolice department\b"#, #"\bprincipal\b"#, #"\bcompetent authority\b"#, #"\bgovernment of\b"#]]),
        .init(type: .bonafideCertificate, primaryPatterns: [#"\bbonafide certificate\b"#, #"\bbona fide certificate\b"#, #"\bstudy certificate\b"#], contextGroups: [[#"\bstudying in\b"#, #"\benrolled in\b"#, #"\bstudent of\b"#], [#"\binstitution\b"#, #"\bprincipal\b"#, #"\bacademic year\b"#]]),
        .init(type: .transferCertificate, primaryPatterns: [#"\btransfer certificate\b"#, #"\btc no\b"#], contextGroups: [[#"\btransferred from\b"#, #"\bleaving the institution\b"#, #"\bdate of leaving\b"#], [#"\bschool\b"#, #"\bcollege\b"#, #"\bprincipal\b"#]]),
        .init(type: .migrationCertificate, primaryPatterns: [#"\bmigration certificate\b"#, #"\bcertificate of migration\b"#], contextGroups: [[#"\buniversity\b"#, #"\bboard of education\b"#, #"\bstudent enrollment\b"#], [#"\bqualified the examination\b"#, #"\badmission to another\b"#, #"\bregistrar\b"#]]),
        .init(type: .schoolLeavingCertificate, primaryPatterns: [#"\bschool leaving certificate\b"#, #"\bleaving certificate\b"#, #"\bschool leaving\b"#], contextGroups: [[#"\bdate of leaving\b"#, #"\blast attended\b"#, #"\bconduct\b"#], [#"\bschool\b"#, #"\bprincipal\b"#, #"\bstudent\b"#]]),
        .init(type: .diplomaCertificate, primaryPatterns: [#"\bdiploma certificate\b"#, #"\bdiploma in\b"#], contextGroups: [[#"\bawarded the diploma\b"#, #"\bhas completed\b"#, #"\bpolytechnic\b"#], [#"\binstitution\b"#, #"\bboard\b"#, #"\bdate of issue\b"#]]),
        .init(type: .admissionLetter, primaryPatterns: [#"\badmission letter\b"#, #"\bletter of admission\b"#, #"\boffer of admission\b"#], contextGroups: [[#"\badmitted to\b"#, #"\bprogram/course\b"#, #"\bacademic session\b"#], [#"\buniversity\b"#, #"\bcollege\b"#, #"\binstitution\b"#]]),
        .init(type: .appointmentLetter, primaryPatterns: [#"\bappointment letter\b"#, #"\bletter of appointment\b"#], contextGroups: [[#"\bappointed as\b"#, #"\bdate of joining\b"#, #"\bdesignation\b"#], [#"\bemployer\b"#, #"\bterms of employment\b"#, #"\bdepartment\b"#]]),
        .init(type: .experienceCertificate, primaryPatterns: [#"\bexperience certificate\b"#, #"\bcertificate of experience\b"#, #"\bemployment verification letter\b"#], contextGroups: [[#"\bworked with us\b"#, #"\bperiod of employment\b"#, #"\bfrom .* to .*"#], [#"\bdesignation\b"#, #"\bemployer\b"#, #"\bcompany\b"#]]),
        .init(type: .relievingLetter, primaryPatterns: [#"\brelieving letter\b"#, #"\bletter of relieving\b"#], contextGroups: [[#"\blast working day\b"#, #"\brelieved from duties\b"#, #"\bresignation accepted\b"#], [#"\bemployer\b"#, #"\bcompany\b"#, #"\bdesignation\b"#]]),
        .init(type: .employeeID, primaryPatterns: [#"\bemployee id card\b"#, #"\bemployee identity card\b"#, #"\bstaff id card\b"#], contextGroups: [[#"\bemployee id\b"#, #"\bstaff number\b"#, #"\bdepartment\b"#], [#"\bcompany\b"#, #"\bemployer\b"#, #"\borganization\b"#]]),
        .init(type: .passbook, primaryPatterns: [#"\bbank passbook\b"#, #"\bpassbook\b"#], contextGroups: [[#"\baccount number\b"#, #"\bbranch\b"#, #"\bifsc\b"#], [#"\bdeposit\b"#, #"\bwithdrawal\b"#, #"\bbalance\b"#]]),
        .init(type: .taxReturn, primaryPatterns: [#"\bincome tax return\b"#, #"\bITR-[1-7]\b"#, #"\btax return\b"#], contextGroups: [[#"\bassessment year\b"#, #"\bfinancial year\b"#, #"\backnowledgement number\b"#], [#"\bincome tax department\b"#, #"\btotal income\b"#, #"\btax paid\b"#]]),
        .init(type: .form16, primaryPatterns: [#"\bform 16\b"#], contextGroups: [[#"\btax deducted at source\b"#, #"\btds certificate\b"#, #"\bdeductor\b"#], [#"\bassessment year\b"#, #"\bpan of employee\b"#, #"\bsalary paid\b"#]]),
        .init(type: .loanStatement, primaryPatterns: [#"\bloan statement\b"#, #"\bloan account statement\b"#], contextGroups: [[#"\bprincipal outstanding\b"#, #"\bloan account number\b"#, #"\bemi\b"#], [#"\binterest rate\b"#, #"brepayment\b"#, #"\bbalance outstanding\b"#]]),
        .init(type: .financialCertificate, primaryPatterns: [#"\bfinancial certificate\b"#, #"\bproof of funds\b"#, #"\bsolvency certificate\b"#], contextGroups: [[#"\bfinancial position\b"#, #"\bavailable balance\b"#, #"\bnet worth\b"#], [#"\bissued by\b"#, #"\bchartered accountant\b"#, #"\bbank manager\b"#]]),
        .init(type: .diagnosticReport, primaryPatterns: [#"\bdiagnostic report\b"#, #"\bpathology report\b"#, #"\bradiology report\b"#], contextGroups: [[#"\bpatient name\b"#, #"\bspecimen\b"#, #"\btest results\b"#], [#"\breference range\b"#, #"\bimpression\b"#, #"\bfindings\b"#]]),
        .init(type: .dischargeSummary, primaryPatterns: [#"\bdischarge summary\b"#, #"\bdischarge report\b"#], contextGroups: [[#"\badmission date\b"#, #"\bdischarge date\b"#, #"\bdiagnosis\b"#], [#"\bhospital\b"#, #"\btreatment\b"#, #"bfollow.up\b"#]]),
        .init(type: .healthInsuranceDocument, primaryPatterns: [#"\bhealth insurance (?:card|document|certificate)\b"#, #"\bmedical insurance card\b"#], contextGroups: [[#"\bmember id\b"#, #"\bpolicy number\b"#, #"\binsured person\b"#], [#"\bcoverage\b"#, #"\binsurer\b"#, #"\bnetwork hospital\b"#]]),
        .init(type: .claimForm, primaryPatterns: [#"\binsurance claim form\b"#, #"\bclaim form\b"#], contextGroups: [[#"\bclaimant\b"#, #"\bclaim number\b"#, #"\bpolicy number\b"#], [#"\binsurer\b"#, #"\bdate of loss\b"#, #"\bamount claimed\b"#]]),
        .init(type: .premiumReceipt, primaryPatterns: [#"\bpremium receipt\b"#, #"\binsurance premium receipt\b"#], contextGroups: [[#"\bpolicy number\b"#, #"\bpremium amount\b"#, #"\bpolicyholder\b"#], [#"\binsurer\b"#, #"\bpayment date\b"#, #"\breceipt number\b"#]]),
        .init(type: .coverageCertificate, primaryPatterns: [#"\bcoverage certificate\b"#, #"\bcertificate of coverage\b"#], contextGroups: [[#"\bcoverage period\b"#, #"\binsured person\b"#, #"\bpolicy number\b"#], [#"\binsurer\b"#, #"\bsum insured\b"#, #"\bbenefits\b"#]]),
        .init(type: .propertyDocuments, primaryPatterns: [#"\bproperty documents?\b"#, #"\bproperty deed\b"#, #"\bsale deed\b"#], contextGroups: [[#"\bproperty address\b"#, #"\bsurvey number\b"#, #"\bplot number\b"#], [#"\bregistrar\b"#, #"\bsub registrar\b"#, #"\bregistration number\b"#]]),
        .init(type: .ownershipCertificate, primaryPatterns: [#"\bownership certificate\b"#, #"\bcertificate of ownership\b"#, #"\btitle deed\b"#], contextGroups: [[#"\bowner name\b"#, #"\bproperty address\b"#, #"\bsurvey number\b"#], [#"\bissued by\b"#, #"\bregistrar\b"#, #"\bmunicipal corporation\b"#]]),
        .init(type: .visa, primaryPatterns: [#"\bvisa\b"#, #"\bvisa application\b"#], contextGroups: [[#"\bentry permit\b"#, #"\bvalid until\b"#, #"\bnumber of entries\b"#], [#"\bconsulate\b"#, #"\bembassy\b"#, #"\bimmigration\b"#]]),
        .init(type: .travelInsurance, primaryPatterns: [#"\btravel insurance\b"#, #"\btravel protection policy\b"#], contextGroups: [[#"\btrip period\b"#, #"\bmedical emergency\b"#, #"\bpolicy number\b"#], [#"\binsurer\b"#, #"\bcoverage\b"#, #"\binsured traveler\b"#]]),
        .init(type: .flightTicket, primaryPatterns: [#"\bflight ticket\b"#, #"\bboarding pass\b"#, #"\be.ticket\b"#], contextGroups: [[#"\bflight number\b"#, #"\bdeparture\b"#, #"\barrival\b"#], [#"\bairline\b"#, #"\bbooking reference\b"#, #"\bpassenger name\b"#]]),
        .init(type: .accommodationBooking, primaryPatterns: [#"\bhotel booking\b"#, #"\baccommodation booking\b"#, #"\bbooking confirmation\b"#], contextGroups: [[#"\bcheck.in\b"#, #"\bcheck.out\b"#, #"\breservation number\b"#], [#"\bguest name\b"#, #"bhotel\b"#, #"\bproperty address\b"#]])
    ]
}

nonisolated struct DocumentMetadataExtractor: Sendable {
    func extract(from text: String, documentType: DocumentType? = nil) -> ExtractedDocumentMetadata {
        var metadata = ExtractedDocumentMetadata()
        metadata.personName = firstCapture(in: text, patterns: [
            #"(?im)^\s*(?:name|employee name|candidate name|patient name|customer name)\s*[:\-]\s*([A-Z][A-Za-z.' -]{1,58})\s*$"#
        ])?.trimmingCharacters(in: .whitespacesAndNewlines)
        metadata.organization = firstCapture(in: text, patterns: [
            #"(?im)^\s*(?:employer|company|bank|hospital|university|institution|issued by|organization|organisation|utility provider)\s*[:\-]\s*([A-Z0-9&.,'() -]{2,60})\s*$"#
        ])?.trimmingCharacters(in: .whitespacesAndNewlines)
        metadata.documentDate = extractDate(from: text)
        metadata.expiryDate = extractExpiryDate(from: text)
        metadata.amount = firstCapture(in: text, patterns: [
            #"(?i)\b(?:total due|amount due|net pay|net salary|premium|balance due|total amount)\s*[:\-]?\s*(?:₹|INR\s?|Rs\.?\s?)?([0-9][0-9,]*(?:\.[0-9]{1,2})?)"#
        ])?.replacingOccurrences(of: ",", with: "")
        metadata.assessmentYear = firstCapture(in: text, patterns: [#"(?i)\b(?:assessment year|financial year)\s*[:\-]?\s*((?:19|20)\d{2}(?:\s*[-/]\s*\d{2,4})?)"#])
        if let documentType {
            metadata.documentNumber = extractDocumentNumber(from: text, type: documentType)
        }
        return metadata
    }

    private func extractDate(from text: String) -> String? {
        if let period = firstCapture(in: text, patterns: [
            #"(?i)\b(?:statement period|bill period|period ending|for the month of)\s*[:\-]?\s*((?:January|February|March|April|May|June|July|August|September|October|November|December)\s+(?:19|20)\d{2})"#
        ]) {
            return normalizedMonthYear(period)
        }
        if let captured = firstCapture(in: text, patterns: [
            #"(?i)\b(?:date of issue|issue date|issued on|document date|statement date|bill date|date)\s*[:\-]?\s*((?:\d{4}[-/]\d{1,2}[-/]\d{1,2})|(?:\d{1,2}[-/]\d{1,2}[-/]\d{4})|(?:(?:January|February|March|April|May|June|July|August|September|October|November|December)\s+\d{1,2},?\s+\d{4})|(?:(?:January|February|March|April|May|June|July|August|September|October|November|December)\s+(?:19|20)\d{2}))"#
        ]) {
            return normalizeDate(captured)
        }
        return nil
    }

    private func extractExpiryDate(from text: String) -> String? {
        guard let captured = firstCapture(in: text, patterns: [
            #"(?i)\b(?:date of expiry|expiry date|expiration date|expires?(?: on)?|valid until|valid through)\s*[:\-]?\s*((?:\d{4}[-/]\d{1,2}[-/]\d{1,2})|(?:\d{1,2}[-/]\d{1,2}[-/]\d{4})|(?:(?:January|February|March|April|May|June|July|August|September|October|November|December)\s+\d{1,2},?\s+\d{4}))"#
        ]) else { return nil }
        return normalizeDate(captured)
    }

    private func extractDocumentNumber(from text: String, type: DocumentType) -> String? {
        let patterns: [String]
        switch type {
        case .aadhaarCard:
            patterns = [#"(?i)\b(?:aadhaar|uid)\s*(?:no\.?|number)?\s*[:\x23-]?\s*(\d{4}[ -]?\d{4}[ -]?\d{4})\b"#, #"\b(\d{4}[ -]?\d{4}[ -]?\d{4})\b"#]
        case .panCard, .taxDocument:
            patterns = [#"(?i)\bpan\s*(?:no\.?|number)?\s*[:\x23-]?\s*([A-Z]{5}\d{4}[A-Z])\b"#, #"\b([A-Z]{5}\d{4}[A-Z])\b"#]
        case .passport:
            patterns = [#"(?i)\bpassport\s*(?:no\.?|number)?\s*[:\x23-]?\s*([A-Z]\d{7})\b"#]
        case .voterID:
            patterns = [#"(?i)\b(?:epic|voter id)\s*(?:no\.?|number)?\s*[:\x23-]?\s*([A-Z]{3}\d{7})\b"#]
        case .drivingLicence:
            patterns = [#"(?i)\b(?:driving )?licen[cs]e\s*(?:no\.?|number)?\s*[:\x23-]?\s*([A-Z0-9/-]{8,20})\b"#]
        default:
            patterns = []
        }
        return firstCapture(in: text, patterns: patterns)?.uppercased().replacingOccurrences(of: " ", with: "")
    }

    private func firstCapture(in text: String, patterns: [String]) -> String? {
        for pattern in patterns {
            guard let expression = try? NSRegularExpression(pattern: pattern),
                  let match = expression.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)),
                  match.numberOfRanges > 1,
                  let range = Range(match.range(at: 1), in: text) else { continue }
            let value = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { return value }
        }
        return nil
    }

    private func normalizedMonthYear(_ raw: String) -> String {
        let parts = raw.split(whereSeparator: \.isWhitespace)
        guard parts.count >= 2 else { return raw }
        return "\(parts[0].capitalized) \(parts[1])"
    }

    private func normalizeDate(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for format in ["yyyy-MM-dd", "yyyy/MM/dd", "dd/MM/yyyy", "dd-MM-yyyy", "MMMM d, yyyy", "MMMM dd, yyyy", "MMMM yyyy"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.isLenient = false
            formatter.dateFormat = format
            if let date = formatter.date(from: value) {
                if format == "MMMM yyyy" { return formatter.string(from: date) }
                let iso = DateFormatter()
                iso.locale = Locale(identifier: "en_US_POSIX")
                iso.dateFormat = "yyyy-MM-dd"
                return iso.string(from: date)
            }
        }
        return value
    }
}

nonisolated struct SuggestedFilenameGenerator: Sendable {
    func filename(type: DocumentType, metadata: ExtractedDocumentMetadata, originalFilename: String) -> String {
        var components = [type.filenameToken]
        if type == .taxDocument, let year = metadata.assessmentYear {
            components.append(yearToken(year))
        } else if let date = metadata.documentDate {
            let token = type == .bankStatement ? monthYearToken(date) : yearToken(date)
            if !token.isEmpty { components.append(token) }
        }
        let ext = URL(fileURLWithPath: originalFilename).pathExtension
        let safeExtension = ext.range(of: #"^[A-Za-z0-9]{1,10}$"#, options: .regularExpression) == nil ? "pdf" : ext.lowercased()
        return "\(components.joined(separator: "_" )).\(safeExtension)"
    }

    private func yearToken(_ value: String) -> String {
        let result = value.range(of: #"(?:19|20)\d{2}"#, options: .regularExpression).map { String(value[$0]) } ?? ""
        return result
    }

    private func monthYearToken(_ value: String) -> String {
        if let range = value.range(of: #"(?i)\b(?:January|February|March|April|May|June|July|August|September|October|November|December)\s+(?:19|20)\d{2}\b"#, options: .regularExpression) {
            return value[range].split(separator: " ").joined(separator: "_")
        }
        if let iso = value.range(of: #"\b(?:19|20)\d{2}-\d{2}-\d{2}\b"#, options: .regularExpression) {
            let parts = value[iso].split(separator: "-")
            if parts.count == 3,
               let month = Int(parts[1]), (1...12).contains(month), let year = Int(parts[0]) {
                var components = DateComponents(); components.year = year; components.month = month; components.day = 1
                if let date = Calendar(identifier: .gregorian).date(from: components) {
                    let formatter = DateFormatter(); formatter.locale = Locale(identifier: "en_US_POSIX"); formatter.dateFormat = "MMMM_yyyy"
                    return formatter.string(from: date)
                }
            }
        }
        return yearToken(value)
    }
}
