import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import XCTest
@testable import DocumentIntelligence

final class CollectionExportServiceTests: XCTestCase {
    func testCombinedPDFAndZIPExportPreserveMultipleOriginalTypes() async throws {
        let fixtureDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("DoculetExportTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: fixtureDirectory) }

        let pdfURL = fixtureDirectory.appendingPathComponent("passport-pages.pdf")
        let imageURL = fixtureDirectory.appendingPathComponent("portrait.png")
        let unknownURL = fixtureDirectory.appendingPathComponent("supporting-data.bin")
        try makePDF(at: pdfURL, pages: 2)
        try makePNG(at: imageURL)
        let unknownBytes = Data([0, 1, 2, 3, 0xfe, 0xff, 0x41])
        try unknownBytes.write(to: unknownURL)
        let originalPDF = try Data(contentsOf: pdfURL)
        let originalImage = try Data(contentsOf: imageURL)

        let matchedID = UUID()
        let missingID = UUID()
        let documents = [
            exportDocument(matchedID, pdfURL, "passport-pages.pdf"),
            exportDocument(UUID(), imageURL, "portrait.png"),
            exportDocument(UUID(), unknownURL, "supporting-data.bin")
        ]
        let requirements = [
            CollectionExportRequirement(id: matchedID, name: "Passport copy", isMandatory: true, state: "Matched", matchedDocumentID: matchedID, matchedDocumentFilename: "passport-pages.pdf"),
            CollectionExportRequirement(id: missingID, name: "Proof of address", isMandatory: true, state: "Missing", matchedDocumentID: nil, matchedDocumentFilename: nil)
        ]
        let service = CollectionExportService()

        let pdfResult = try await service.export(CollectionExportRequest(
            collectionName: "University Admission", purpose: "University Admission", generatedAt: .now,
            format: .combinedPDF, includeImagesAsPDFPages: true, documents: documents, requirements: requirements
        ))
        defer { service.cleanup(pdfResult) }
        let combinedPDF = try XCTUnwrap(pdfResult.shareURLs.first)
        let combined = try XCTUnwrap(PDFDocument(url: combinedPDF))
        XCTAssertGreaterThanOrEqual(combined.pageCount, 4, "Summary + two source PDF pages + converted image page")
        let extractedSummary = (0..<combined.pageCount).compactMap { combined.page(at: $0)?.string }.joined(separator: "\n")
        XCTAssertTrue(extractedSummary.contains("Proof of address"))
        XCTAssertTrue(extractedSummary.contains("MISSING"))
        XCTAssertTrue(extractedSummary.contains("supporting-data.bin"))

        let zipResult = try await service.export(CollectionExportRequest(
            collectionName: "University Admission", purpose: "University Admission", generatedAt: .now,
            format: .zipArchive, includeImagesAsPDFPages: true, documents: documents, requirements: requirements
        ))
        defer { service.cleanup(zipResult) }
        let archive = try XCTUnwrap(zipResult.shareURLs.first)
        let listing = try run("/usr/bin/unzip", arguments: ["-Z1", archive.path])
        XCTAssertTrue(listing.contains("Collection Summary.pdf"))
        XCTAssertTrue(listing.contains("Documents/passport-pages.pdf"))
        XCTAssertTrue(listing.contains("Documents/portrait.png"))
        XCTAssertTrue(listing.contains("Documents/supporting-data.bin"))
        XCTAssertFalse(listing.contains("Proof of address"), "Missing requirements must never become attachments")

        let extractionDirectory = fixtureDirectory.appendingPathComponent("unzipped", isDirectory: true)
        try FileManager.default.createDirectory(at: extractionDirectory, withIntermediateDirectories: true)
        _ = try run("/usr/bin/unzip", arguments: ["-q", archive.path, "-d", extractionDirectory.path])
        XCTAssertEqual(try Data(contentsOf: extractionDirectory.appendingPathComponent("Documents/passport-pages.pdf")), originalPDF)
        XCTAssertEqual(try Data(contentsOf: extractionDirectory.appendingPathComponent("Documents/portrait.png")), originalImage)
        XCTAssertEqual(try Data(contentsOf: extractionDirectory.appendingPathComponent("Documents/supporting-data.bin")), unknownBytes)
        XCTAssertEqual(try Data(contentsOf: pdfURL), originalPDF, "Export must not alter the vault original")
        XCTAssertEqual(try Data(contentsOf: imageURL), originalImage, "Export must not alter the vault original")
    }

    func testIndividualOriginalsIncludeSummaryAndKeepBytes() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("DoculetOriginalExportTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appendingPathComponent("unclassified.dat")
        let bytes = Data("preserve me".utf8)
        try bytes.write(to: source)
        let service = CollectionExportService()
        let result = try await service.export(CollectionExportRequest(
            collectionName: "Records", purpose: "Records", generatedAt: .now, format: .originalFiles,
            includeImagesAsPDFPages: false, documents: [exportDocument(UUID(), source, "unclassified.dat")], requirements: []
        ))
        defer { service.cleanup(result) }
        XCTAssertEqual(result.shareURLs.count, 2)
        XCTAssertEqual(try Data(contentsOf: result.shareURLs[1]), bytes)
        XCTAssertEqual(try Data(contentsOf: source), bytes)
        XCTAssertTrue(FileManager.default.fileExists(atPath: result.cleanupDirectory.path))
        service.cleanup(result)
        XCTAssertFalse(FileManager.default.fileExists(atPath: result.cleanupDirectory.path))
    }

    private func exportDocument(_ id: UUID, _ url: URL, _ filename: String) -> CollectionExportDocument {
        CollectionExportDocument(id: id, sourceURL: url, originalFilename: filename, documentTypeName: nil, fileSize: 0, requirementNames: [])
    }

    private func makePDF(at url: URL, pages: Int) throws {
        var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let context = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else { throw CollectionExportError.invalidPDFOutput }
        for _ in 0..<pages { context.beginPDFPage(nil); context.endPDFPage() }
        context.closePDF()
    }

    private func makePNG(at url: URL) throws {
        guard let context = CGContext(data: nil, width: 40, height: 40, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let image = context.makeImage(), let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw CollectionExportError.unsupportedImage(url.lastPathComponent)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CollectionExportError.unsupportedImage(url.lastPathComponent) }
    }

    private func run(_ executable: String, arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw NSError(domain: "CollectionExportServiceTests", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: String(decoding: data, as: UTF8.self)])
        }
        return String(decoding: data, as: UTF8.self)
    }
}
