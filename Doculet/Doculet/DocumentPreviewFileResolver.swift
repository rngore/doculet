import Foundation
import UniformTypeIdentifiers

enum DocumentPreviewKind: Equatable {
    case pdf
    case image
    case quickLook
    case unsupported
}

struct DocumentPreviewFileResolver {
    func resolve(_ url: URL) throws -> URL {
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path) else { throw DocumentPreviewFileError.missing(url.lastPathComponent) }
        guard FileManager.default.isReadableFile(atPath: url.path) else { throw DocumentPreviewFileError.unreadable(url.lastPathComponent) }
        do {
            let handle = try FileHandle(forReadingFrom: url)
            try handle.close()
        } catch {
            throw DocumentPreviewFileError.accessDenied(url.lastPathComponent, error.localizedDescription)
        }
        return url
    }

    func kind(for url: URL) -> DocumentPreviewKind {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return .unsupported }
        if type.conforms(to: .pdf) { return .pdf }
        if type.conforms(to: .image) { return .image }
        return type.isDynamic ? .unsupported : .quickLook
    }
}

enum DocumentPreviewFileError: LocalizedError {
    case missing(String)
    case unreadable(String)
    case accessDenied(String, String)

    var errorDescription: String? {
        switch self {
        case .missing(let name): "The stored original “\(name)” is missing from Doculet’s private storage."
        case .unreadable(let name): "Doculet found “\(name)” but cannot read it. Unlock the device and try again."
        case .accessDenied(let name, let detail): "Doculet couldn’t open “\(name)”: \(detail)"
        }
    }
}
