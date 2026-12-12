import Foundation
import AppKit
import ImageIO
import PDFKit
import XCTest
@testable import DocumentIntelligence

final class DocumentPreviewFileResolverTests: XCTestCase {
    private let resolver = DocumentPreviewFileResolver()

    func testPDFUsesPDFKitAndPreservesEveryPage() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let imageData = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/6y8AAAAASUVORK5CYII=")!
        let source = CGImageSourceCreateWithData(imageData as CFData, nil)!
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        let pdf = PDFDocument()
        let nsImage = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        pdf.insert(PDFPage(image: nsImage)!, at: 0)
        pdf.insert(PDFPage(image: nsImage)!, at: 1)
        let url = directory.appendingPathComponent("two-pages.pdf")
        XCTAssertTrue(pdf.write(to: url))

        let resolved = try resolver.resolve(url)
        XCTAssertEqual(resolver.kind(for: resolved), .pdf)
        XCTAssertEqual(PDFDocument(url: resolved)?.pageCount, 2)
    }

    func testCommonImageExtensionsUseNativeImagePreview() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        for ext in ["jpg", "jpeg", "png", "heic"] {
            let url = directory.appendingPathComponent("synthetic.\(ext)")
            try Data([0x01, 0x02, 0x03]).write(to: url)
            XCTAssertEqual(try resolver.resolve(url), url)
            XCTAssertEqual(resolver.kind(for: url), .image, "Expected \(ext) to use the image preview")
        }
    }

    func testMissingFileReportsARealFileError() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("pdf")
        XCTAssertThrowsError(try resolver.resolve(url)) { error in
            XCTAssertTrue(error.localizedDescription.contains(url.lastPathComponent))
            XCTAssertTrue(error.localizedDescription.localizedCaseInsensitiveContains("missing"))
        }
    }

    func testRecognizedNonImageFilesUseQuickLookAndUnknownTypesAreUnsupported() {
        XCTAssertEqual(resolver.kind(for: URL(fileURLWithPath: "sample.rtf")), .quickLook)
        XCTAssertEqual(resolver.kind(for: URL(fileURLWithPath: "sample.unknownformat")), .unsupported)
    }
}
