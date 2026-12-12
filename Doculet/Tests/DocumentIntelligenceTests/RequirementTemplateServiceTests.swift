import XCTest
@testable import DocumentIntelligence

final class RequirementTemplateServiceTests: XCTestCase {
    func testBundledPassportTemplateLoadsWithStableKeysAndSourceMetadata() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("Doculet/Resources/RequirementTemplates.json"))
        let library = try RequirementTemplateService().loadTemplates(from: data)
        let passport = try XCTUnwrap(library.templates.first)

        XCTAssertEqual(passport.country, "India")
        XCTAssertEqual(passport.application, "Fresh Passport")
        XCTAssertEqual(passport.applicant, "Adult")
        XCTAssertEqual(passport.scheme, "Normal")
        XCTAssertTrue(passport.sourceURL.hasPrefix("https://www.passportindia.gov.in/"))
        XCTAssertFalse(passport.disclaimer.isEmpty)
        XCTAssertEqual(Set(passport.requirements.map(\.id)).count, passport.requirements.count)
        XCTAssertTrue(passport.requirements.contains { $0.id.hasSuffix(".dob-proof") && $0.isMandatory })
        XCTAssertTrue(passport.requirements.contains { $0.id.hasSuffix(".present-address") && $0.isMandatory })
        XCTAssertTrue(passport.requirements.contains { $0.id.hasSuffix(".non-ecr") && !$0.isMandatory && $0.applicability == "conditional" })
        XCTAssertTrue(passport.requirements.contains { $0.id.hasSuffix(".appointment-confirmation") && $0.applicability == "optional" })
    }

    func testMalformedTemplateDataFailsClearly() {
        XCTAssertThrowsError(try RequirementTemplateService().loadTemplates(from: Data("{}".utf8)))
    }
}
