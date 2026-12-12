import XCTest
@testable import DocumentIntelligence

final class DocumentIntelligenceEngineTests: XCTestCase {
    private let engine = DocumentClassificationEngine()
    private let extractor = DocumentMetadataExtractor()
    private let filenames = SuggestedFilenameGenerator()

    func testPANNeedsDocumentContextAndExtractsOnlyPrintedFields() {
        let syntheticOCR = """
        INCOME TAX DEPARTMENT
        PERMANENT ACCOUNT NUMBER CARD
        Permanent Account Number: ABCDE1234F
        Name: SAMPLE PERSON
        Date of Birth: 02/05/1990
        """

        let classification = engine.classify(text: syntheticOCR)
        XCTAssertEqual(classification.documentType, .panCard)
        XCTAssertGreaterThanOrEqual(classification.confidence, 0.62)
        XCTAssertFalse(classification.needsReview)

        let metadata = extractor.extract(from: syntheticOCR, documentType: classification.documentType)
        XCTAssertEqual(metadata.documentNumber, "ABCDE1234F")
        XCTAssertEqual(metadata.personName, "SAMPLE PERSON")
        XCTAssertNil(metadata.organization)
        XCTAssertEqual(filenames.filename(type: .panCard, metadata: metadata, originalFilename: "scan.pdf"), "PAN_Card.pdf")
    }

    func testSingleKeywordDoesNotClassify() {
        let classification = engine.classify(text: "PAN")
        XCTAssertNil(classification.documentType)
        XCTAssertTrue(classification.needsReview)
    }

    func testBankStatementUsesContextAndStatementMonthForFilename() {
        let syntheticOCR = """
        BANK STATEMENT
        Statement Period: March 2026
        Opening Balance: INR 12,000.00
        Closing Balance: INR 15,200.00
        IFSC: ABCD0123456
        """

        let classification = engine.classify(text: syntheticOCR)
        XCTAssertEqual(classification.documentType, .bankStatement)
        let metadata = extractor.extract(from: syntheticOCR, documentType: classification.documentType)
        XCTAssertEqual(metadata.documentDate, "March 2026")
        XCTAssertEqual(filenames.filename(type: .bankStatement, metadata: metadata, originalFilename: "statement.PDF"), "Bank_Statement_March_2026.pdf")
    }

    func testDegreeCertificateDateUsesYearOnlyInFilename() {
        let syntheticOCR = """
        UNIVERSITY DEGREE CERTIFICATE
        This certifies that SAMPLE STUDENT has been awarded the Bachelor of Science degree.
        Date of Issue: 12/03/2025
        """

        let classification = engine.classify(text: syntheticOCR)
        XCTAssertEqual(classification.documentType, .degreeCertificate)
        let metadata = extractor.extract(from: syntheticOCR, documentType: classification.documentType)
        XCTAssertEqual(filenames.filename(type: .degreeCertificate, metadata: metadata, originalFilename: "degree.pdf"), "Degree_Certificate_2025.pdf")
    }

    func testExpiryDateExtractorOnlyReadsExplicitlyLabeledExpiry() {
        let explicit = "PASSPORT\nDATE OF EXPIRY: 2030-04-21"
        XCTAssertEqual(extractor.extract(from: explicit, documentType: .passport).expiryDate, "2030-04-21")

        let unlabeled = "PASSPORT\nDate of issue: 2025-04-21\nBirth: 2000-01-01"
        XCTAssertNil(extractor.extract(from: unlabeled, documentType: .passport).expiryDate)
    }

    func testUnknownTextNeedsReviewAndDoesNotInventMetadata() {
        let syntheticOCR = """
        SAMPLE DOCUMENT
        Text without an identifying title or labelled values.
        """

        let classification = engine.classify(text: syntheticOCR)
        XCTAssertNil(classification.documentType)
        XCTAssertTrue(classification.needsReview)
        let metadata = extractor.extract(from: syntheticOCR)
        XCTAssertNil(metadata.documentNumber)
        XCTAssertNil(metadata.personName)
        XCTAssertNil(metadata.organization)
        XCTAssertNil(metadata.documentDate)
        XCTAssertNil(metadata.amount)
    }

    func testRulesAndThresholdCanBeConfigured() {
        let customRule = DocumentClassificationRule(
            type: .resume,
            primaryPatterns: [#"\bportfolio document\b"#],
            contextGroups: [[#"\bskills\b"#], [#"\bprojects\b"#]]
        )
        let customEngine = DocumentClassificationEngine(rules: [customRule], confidenceThreshold: 0.95)
        let result = customEngine.classify(text: "Portfolio document Skills Projects")
        XCTAssertNil(result.documentType)
        XCTAssertTrue(result.needsReview)
        XCTAssertGreaterThan(result.confidence, 0)
    }

    func testEverySupportedTypeHasContextualSyntheticOCRCoverage() {
        let examples: [(DocumentType, String)] = [
            (.aadhaarCard, "AADHAAR CARD\nUNIQUE IDENTIFICATION AUTHORITY OF INDIA\nAADHAAR NUMBER: 1234 5678 9012\nGOVERNMENT OF INDIA\nDATE OF BIRTH: 01/01/2000\nGENDER: SAMPLE"),
            (.panCard, "PERMANENT ACCOUNT NUMBER CARD\nINCOME TAX DEPARTMENT\nDATE OF BIRTH: 01/01/2000\nPAN: ABCDE1234F"),
            (.passport, "PASSPORT\nMINISTRY OF EXTERNAL AFFAIRS\nPASSPORT OFFICE\nNATIONALITY: SAMPLE\nDATE OF ISSUE: 01/01/2020"),
            (.voterID, "ELECTOR PHOTO IDENTITY CARD\nELECTION COMMISSION\nCONSTITUENCY: SAMPLE\nVOTER NAME: SAMPLE PERSON"),
            (.drivingLicence, "DRIVING LICENCE\nTRANSPORT DEPARTMENT\nCLASS OF VEHICLE: SAMPLE\nDATE OF ISSUE: 01/01/2020"),
            (.birthCertificate, "BIRTH CERTIFICATE\nREGISTRAR OF BIRTHS\nREGISTRATION NUMBER: SAMPLE\nDATE OF BIRTH: 01/01/2000\nPLACE OF BIRTH: SAMPLE"),
            (.bankStatement, "BANK STATEMENT\nSTATEMENT PERIOD: March 2026\nOPENING BALANCE: INR 100\nCLOSING BALANCE: INR 120\nACCOUNT NUMBER: SAMPLE"),
            (.salarySlip, "SALARY SLIP\nEMPLOYEE ID: SAMPLE\nDEPARTMENT: SAMPLE\nGROSS EARNINGS: INR 100\nDEDUCTIONS: INR 5\nNET PAY: INR 95"),
            (.resume, "RESUME\nPROFESSIONAL EXPERIENCE\nEDUCATION\nSKILLS"),
            (.offerLetter, "OFFER LETTER\nJOB TITLE: SAMPLE\nCOMPENSATION: INR 100\nTERMS OF EMPLOYMENT"),
            (.degreeCertificate, "UNIVERSITY DEGREE CERTIFICATE\nBACHELOR OF SCIENCE\nDEGREE HAS BEEN AWARDED\nDATE OF ISSUE: 12/03/2025"),
            (.marksheet, "MARKSHEET\nSUBJECT: SAMPLE\nTOTAL MARKS: 100\nSEMESTER: SAMPLE\nRESULT: PASS"),
            (.medicalPrescription, "MEDICAL PRESCRIPTION\nDOSAGE: SAMPLE\nPRESCRIBED BY: DOCTOR\nPATIENT: SAMPLE"),
            (.medicalReport, "MEDICAL REPORT\nPATIENT NAME: SAMPLE\nLABORATORY REPORT\nTEST RESULTS\nREFERENCE RANGE: SAMPLE"),
            (.insurancePolicy, "INSURANCE POLICY\nPOLICY NUMBER: SAMPLE\nPREMIUM: INR 100\nCOVERAGE: SAMPLE\nBENEFICIARY: SAMPLE"),
            (.utilityBill, "ELECTRICITY BILL\nAMOUNT DUE: INR 100\nDUE DATE: 01/01/2026\nSERVICE ADDRESS: SAMPLE\nMETER READING: 10"),
            (.rentalAgreement, "RENTAL AGREEMENT\nLANDLORD: SAMPLE\nTENANT: SAMPLE\nMONTHLY RENT: INR 100\nLEASE TERM: 12 MONTHS"),
            (.taxDocument, "INCOME TAX RETURN\nASSESSMENT YEAR: 2025-26\nTAXABLE INCOME: INR 100\nTAX DEDUCTED AT SOURCE: INR 5")
        ]

        for (expectedType, text) in examples {
            let result = engine.classify(text: text)
            XCTAssertEqual(result.documentType, expectedType, "Failed to classify synthetic \(expectedType.displayName) text")
            XCTAssertEqual(result.category, expectedType.category)
            XCTAssertFalse(result.needsReview)
        }
    }

    func testGovernmentCertificateTypesRequireDocumentAndAuthorityContext() {
        let examples: [(DocumentType, String)] = [
            (.domicileCertificate, "DOMICILE CERTIFICATE\nOffice of the District Magistrate\nIssued by the Revenue Department\nCertificate Number: SAMPLE"),
            (.incomeCertificate, "INCOME CERTIFICATE\nAnnual family income\nIssued by the Tehsildar\nCertificate Number: SAMPLE"),
            (.birthCertificate, "BIRTH CERTIFICATE\nRegistrar of Births\nDate of Birth: 01/01/2000\nRegistration Number: SAMPLE"),
            (.casteCertificate, "CASTE CERTIFICATE\nScheduled Caste\nIssued by the Revenue Department\nCertificate Number: SAMPLE"),
            (.residenceCertificate, "RESIDENCE CERTIFICATE\nResident of the district\nIssued by the Tehsildar\nCertificate Number: SAMPLE")
        ]

        for (expected, text) in examples {
            let result = engine.classify(text: text)
            XCTAssertEqual(result.documentType, expected, "Failed to identify \(expected.displayName)")
            XCTAssertGreaterThanOrEqual(result.confidence, 0.62)
            XCTAssertFalse(result.needsReview)
        }

        let authorityOnly = engine.classify(text: "OFFICE OF THE DISTRICT MAGISTRATE\nOFFICE ORDER\nReference Number: SAMPLE")
        XCTAssertNil(authorityOnly.documentType, "An issuing authority alone must not determine the document type")
        XCTAssertTrue(authorityOnly.needsReview)
    }

    func testPermanentResidentCertificateAliasRemainsAmbiguousWithoutJurisdictionContext() {
        let result = engine.classify(text: "PERMANENT RESIDENT CERTIFICATE\nOffice of the District Magistrate\nIssued by the Revenue Department\nCertificate Number: SAMPLE")
        XCTAssertNil(result.documentType)
        XCTAssertTrue(result.needsReview)
        XCTAssertGreaterThanOrEqual(result.confidence, 0.62)
    }

    func testPersistedCustomTaxonomyTypeCanBeClassifiedFromAliasAndContext() {
        let type = TaxonomyTypeDefinition(
            id: "custom:test-clearance",
            displayName: "Community Health Clearance",
            categoryRaw: "health",
            aliases: ["local clinic clearance"]
        )
        let result = engine.classify(text: "LOCAL CLINIC CLEARANCE\nCertificate Number: SAMPLE\nIssued by District Clinic", customTypes: [type])
        XCTAssertEqual(result.typeIdentifier, type.id)
        XCTAssertEqual(result.displayName, type.displayName)
        XCTAssertEqual(result.categoryRaw, "health")
        XCTAssertTrue(result.needsReview == false)
    }
}
