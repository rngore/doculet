import PDFKit
import QuickLook
import SwiftUI
import UIKit

struct DocumentPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL
    let filename: String
    @State private var image: UIImage?
    @State private var imageError: String?

    private var previewKind: DocumentPreviewKind { DocumentPreviewFileResolver().kind(for: url) }
    private var isPDF: Bool { previewKind == .pdf }
    private var isImage: Bool { previewKind == .image }

    var body: some View {
        NavigationStack {
            Group {
                if isPDF {
                    PDFDocumentPreview(url: url)
                } else if isImage {
                    if let image {
                        ZoomableDocumentImage(image: image)
                    } else {
                        ContentUnavailableView("Image unavailable", systemImage: "photo", description: Text(imageError ?? "Doculet couldn’t read this image file."))
                    }
                } else if previewKind == .quickLook {
                    QuickLookDocumentPreview(url: url)
                } else {
                    ContentUnavailableView("Preview unavailable", systemImage: "doc.questionmark", description: Text("This file type doesn’t have a preview available on this device."))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemBackground))
            .navigationTitle(filename)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .task(id: url) {
            guard isImage else { return }
            do {
                let data = try Data(contentsOf: url, options: [.mappedIfSafe])
                guard let decoded = UIImage(data: data) else { throw PreviewImageError.cannotDecode }
                image = decoded
            } catch {
                imageError = error.localizedDescription
            }
        }
    }
}

private struct PDFDocumentPreview: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.displaysPageBreaks = true
        view.backgroundColor = .secondarySystemBackground
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document?.documentURL != url { view.document = PDFDocument(url: url) }
    }
}

private struct QuickLookDocumentPreview: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {
        context.coordinator.url = url
        controller.reloadData()
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { url as NSURL }
    }
}

private struct ZoomableDocumentImage: View {
    let image: UIImage
    @State private var zoom = 1.0
    @State private var zoomStart = 1.0

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(zoom)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(MagnificationGesture().onChanged { zoom = min(max(zoomStart * $0, 1), 6) }.onEnded { _ in zoomStart = zoom })
                .onTapGesture(count: 2) { withAnimation(.snappy) { zoom = zoom > 1 ? 1 : 2.5; zoomStart = zoom } }
        }
        .background(Color(uiColor: .secondarySystemBackground))
    }
}

private enum PreviewImageError: LocalizedError {
    case cannotDecode
    var errorDescription: String? { "The image file is readable, but its image data couldn’t be decoded." }
}
