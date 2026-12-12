import CryptoKit
import Foundation
import UniformTypeIdentifiers

struct StagedImportFile: Identifiable, Hashable, Sendable {
    let id: UUID
    let originalFilename: String
    let stagedURL: URL
    let storedFilename: String
    let contentTypeIdentifier: String
    let sha256: String
    let fileSize: Int64
    let isUnclassified: Bool
    let isScannedDocument: Bool
    var duplicateOfFilename: String?

    nonisolated init(originalFilename: String, stagedURL: URL, contentTypeIdentifier: String, sha256: String, fileSize: Int64, isUnclassified: Bool, isScannedDocument: Bool = false, duplicateOfFilename: String? = nil) {
        self.id = UUID()
        self.originalFilename = originalFilename
        self.stagedURL = stagedURL
        self.storedFilename = "\(UUID().uuidString)-\(URL(fileURLWithPath: originalFilename).lastPathComponent)"
        self.contentTypeIdentifier = contentTypeIdentifier
        self.sha256 = sha256
        self.fileSize = fileSize
        self.isUnclassified = isUnclassified
        self.isScannedDocument = isScannedDocument
        self.duplicateOfFilename = duplicateOfFilename
    }
}

enum FileStorageError: LocalizedError {
    case cannotAccessFile(String)
    case couldNotCopyFile(String)
    case storageUnavailable

    var errorDescription: String? {
        switch self {
        case .cannotAccessFile(let name): "Doculet couldn’t access “\(name)”. Please choose it again."
        case .couldNotCopyFile(let name): "“\(name)” couldn’t be copied into Doculet. Check that it’s available and that your device has enough free space."
        case .storageUnavailable: "Doculet couldn’t prepare protected local storage. Please try again."
        }
    }
}

actor FileStorageService {
    private let fileManager = FileManager.default
    private let configuredSupportDirectory: URL?

    init(applicationSupportDirectory: URL? = nil) {
        configuredSupportDirectory = applicationSupportDirectory
    }

    private var applicationSupport: URL {
        configuredSupportDirectory ?? fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    private var stagingDirectory: URL { applicationSupport.appendingPathComponent("ImportStaging", isDirectory: true) }
    private var libraryDirectory: URL { applicationSupport.appendingPathComponent("ImportedDocuments", isDirectory: true) }
    private var deletionDirectory: URL { applicationSupport.appendingPathComponent("DeletionStaging", isDirectory: true) }

    func stage(_ sourceURL: URL, progress: @escaping @MainActor @Sendable (Int64, Int64) -> Void = { _, _ in }) async throws -> StagedImportFile {
        try prepareDirectories()
        let hasAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if hasAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        let filename = sourceURL.lastPathComponent
        let destination = stagingDirectory.appendingPathComponent("\(UUID().uuidString)-\(filename)")
        do {
            let (size, hash) = try await copyAndHash(sourceURL, to: destination, progress: progress)
            try setProtection(on: destination)
            let type = contentType(for: sourceURL.pathExtension)
            return StagedImportFile(
                originalFilename: filename,
                stagedURL: destination,
                contentTypeIdentifier: type.identifier,
                sha256: hash,
                fileSize: size,
                isUnclassified: !type.conforms(to: .pdf) && !type.conforms(to: .image)
            )
        } catch {
            try? fileManager.removeItem(at: destination)
            if error is CancellationError { throw error }
            if let storageError = error as? FileStorageError { throw storageError }
            throw FileStorageError.couldNotCopyFile(filename)
        }
    }

    func stageScannedPDF(_ data: Data, filename: String) throws -> StagedImportFile {
        try prepareDirectories()
        let destination = stagingDirectory.appendingPathComponent("\(UUID().uuidString)-\(filename)")
        do {
            try data.write(to: destination, options: .atomic)
            try setProtection(on: destination)
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            return StagedImportFile(
                originalFilename: filename,
                stagedURL: destination,
                contentTypeIdentifier: UTType.pdf.identifier,
                sha256: hash,
                fileSize: Int64(data.count),
                isUnclassified: false,
                isScannedDocument: true
            )
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
    }

    func commit(_ stagedFile: StagedImportFile) throws {
        try prepareDirectories()
        let destination = libraryDirectory.appendingPathComponent(stagedFile.storedFilename)
        try fileManager.moveItem(at: stagedFile.stagedURL, to: destination)
        do {
            try setProtection(on: destination)
        } catch {
            try? fileManager.moveItem(at: destination, to: stagedFile.stagedURL)
            throw error
        }
    }

    func discard(_ stagedFile: StagedImportFile) throws {
        if fileManager.fileExists(atPath: stagedFile.stagedURL.path) {
            try fileManager.removeItem(at: stagedFile.stagedURL)
        }
    }

    func discardAllStaged() throws {
        if fileManager.fileExists(atPath: stagingDirectory.path) {
            try fileManager.removeItem(at: stagingDirectory)
        }
    }

    func deleteStoredFile(named filename: String) throws {
        let url = libraryDirectory.appendingPathComponent(filename)
        if fileManager.fileExists(atPath: url.path) { try fileManager.removeItem(at: url) }
    }

    /// Moves a file out of the live library so a failed SwiftData save can restore it.
    func stageDeletion(named filename: String) throws -> Bool {
        try prepareDirectories()
        try fileManager.createDirectory(at: deletionDirectory, withIntermediateDirectories: true)
        try setProtection(on: deletionDirectory)
        let source = libraryDirectory.appendingPathComponent(filename)
        guard fileManager.fileExists(atPath: source.path) else { return false }
        let tombstone = deletionDirectory.appendingPathComponent(filename)
        if fileManager.fileExists(atPath: tombstone.path) { try fileManager.removeItem(at: tombstone) }
        try fileManager.moveItem(at: source, to: tombstone)
        do { try setProtection(on: tombstone) }
        catch {
            try? fileManager.moveItem(at: tombstone, to: source)
            throw error
        }
        return true
    }

    func restoreDeletion(named filename: String) throws {
        let tombstone = deletionDirectory.appendingPathComponent(filename)
        guard fileManager.fileExists(atPath: tombstone.path) else { return }
        let destination = libraryDirectory.appendingPathComponent(filename)
        if fileManager.fileExists(atPath: destination.path) { try fileManager.removeItem(at: destination) }
        try fileManager.moveItem(at: tombstone, to: destination)
        try setProtection(on: destination)
    }

    func finalizeDeletion(named filename: String) throws {
        let tombstone = deletionDirectory.appendingPathComponent(filename)
        if fileManager.fileExists(atPath: tombstone.path) { try fileManager.removeItem(at: tombstone) }
    }

    func restoreStagedFile(_ stagedFile: StagedImportFile) throws {
        let storedURL = libraryDirectory.appendingPathComponent(stagedFile.storedFilename)
        if fileManager.fileExists(atPath: storedURL.path) {
            try fileManager.moveItem(at: storedURL, to: stagedFile.stagedURL)
        }
    }

    func storedURL(for filename: String) -> URL {
        libraryDirectory.appendingPathComponent(filename)
    }

    nonisolated static func defaultStoredURL(for filename: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ImportedDocuments", isDirectory: true)
            .appendingPathComponent(filename)
    }

    func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func prepareDirectories() throws {
        do {
            try fileManager.createDirectory(at: stagingDirectory, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: libraryDirectory, withIntermediateDirectories: true)
            try setProtection(on: stagingDirectory)
            try setProtection(on: libraryDirectory)
        } catch {
            throw FileStorageError.storageUnavailable
        }
    }

    private func contentType(for pathExtension: String) -> UTType {
        let ext = pathExtension.lowercased()
        if ext == "pdf" { return .pdf }
        let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp"]
        if imageExtensions.contains(ext) {
            return UTType(filenameExtension: ext, conformingTo: .image) ?? .image
        }
        return UTType(filenameExtension: ext) ?? .data
    }

    private func copyAndHash(_ source: URL, to destination: URL, progress: @escaping @MainActor @Sendable (Int64, Int64) -> Void) async throws -> (Int64, String) {
        let sourceAttributes = try fileManager.attributesOfItem(atPath: source.path)
        let expectedSize = (sourceAttributes[.size] as? NSNumber)?.int64Value ?? 0
        guard fileManager.createFile(atPath: destination.path, contents: nil) else {
            throw FileStorageError.storageUnavailable
        }

        let input = try FileHandle(forReadingFrom: source)
        let output = try FileHandle(forWritingTo: destination)
        defer { try? input.close(); try? output.close() }
        var hasher = SHA256()
        var copied: Int64 = 0
        await progress(copied, expectedSize)
        var lastReported = copied
        while let chunk = try input.read(upToCount: 1_048_576), !chunk.isEmpty {
            try Task.checkCancellation()
            try output.write(contentsOf: chunk)
            hasher.update(data: chunk)
            copied += Int64(chunk.count)
            if copied - lastReported >= 4 * 1_048_576 || copied >= expectedSize {
                await progress(copied, expectedSize)
                lastReported = copied
            }
        }
        return (copied, hasher.finalize().map { String(format: "%02x", $0) }.joined())
    }

    private func setProtection(on url: URL) throws {
        #if os(iOS)
        try fileManager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
        #endif
    }
}
