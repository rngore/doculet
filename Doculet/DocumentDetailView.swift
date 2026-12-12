import SwiftUI

struct DocumentDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let document: StoredDocument
    let library: LibraryViewModel
    @State private var storedFileURL: URL?
    @State private var isLoadingPreview = false
    @State private var previewError: String?
    @State private var showingPreview = false
    @State private var showingEditor = false
    @State private var confirmingDeletion = false

    private var metadata: ExtractedDocumentMetadata { .decode(document.metadataJSON) }
    private var documentType: DocumentType? { document.documentTypeRaw.flatMap(DocumentType.init(rawValue:)) }
    private var documentTypeName: String? { document.documentTypeDisplayName ?? documentType?.displayName }
    private var categoryName: String? { document.categoryDisplayName ?? document.categoryRaw.flatMap(DocumentCategory.init(rawValue:))?.displayName ?? documentType?.category.displayName }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                previewCard
                classificationCard
                if hasMetadata { metadataCard }
                fileCard
                if let error = document.processingError, !error.isEmpty {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 14)).foregroundStyle(.orange).padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 17))
                }
            }
            .padding(20).padding(.bottom, 22)
        }
        .background(DoculetTheme.background(scheme))
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showingEditor = true } label: { Label("Edit name & type", systemImage: "pencil") }
                    Button(role: .destructive) { confirmingDeletion = true } label: { Label("Delete document", systemImage: "trash") }
                } label: { Image(systemName: "ellipsis").foregroundStyle(DoculetTheme.ink(scheme)) }
                .accessibilityLabel("Document actions")
            }
        }
        .task { await loadPreview() }
        .sheet(isPresented: $showingPreview) {
            if let storedFileURL {
                DocumentPreviewSheet(url: storedFileURL, filename: document.originalFilename)
            }
        }
        .sheet(isPresented: $showingEditor) {
            DocumentClassificationEditor(document: document) { type, filename in
                library.updateClassification(document, typeIdentifier: type, filename: filename)
            }
        }
        .confirmationDialog("Delete this document?", isPresented: $confirmingDeletion, titleVisibility: .visible) {
            Button("Delete document", role: .destructive) {
                Task { if await library.deleteDocuments([document]) { dismiss() } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The stored copy and its Doculet record will be removed. The original file is unchanged.")
        }
        .animation(.snappy(duration: 0.28), value: document.classificationNeedsReview)
    }

    private var previewCard: some View {
        VStack(spacing: 15) {
            Image(systemName: fileSymbol)
                .font(.system(size: 32, weight: .light)).foregroundStyle(DoculetTheme.accent(scheme))
                .frame(width: 78, height: 78)
                .background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.18 : 0.65), in: RoundedRectangle(cornerRadius: 23))
            Text(document.suggestedFilename.isEmpty ? document.originalFilename : document.suggestedFilename)
                .font(.system(size: 14, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                .multilineTextAlignment(.center).lineLimit(2)
            if isLoadingPreview {
                ProgressView("Preparing preview…").tint(DoculetTheme.accent(scheme))
            } else if let previewError {
                Label(previewError, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    .multilineTextAlignment(.center)
            } else {
                Button { showingPreview = true } label: {
                    Label("Preview original file", systemImage: "eye")
                }
                .buttonStyle(PrimaryButtonStyle()).disabled(storedFileURL == nil)
            }
        }
        .frame(maxWidth: .infinity).padding(24)
        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 23, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 23, style: .continuous).stroke(DoculetTheme.line.opacity(0.23), lineWidth: 1))
    }

    private var classificationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Recognition")
            LabeledContent("Document type", value: documentTypeName ?? (document.isUnclassified ? "Unclassified file" : "Needs Review"))
            if let categoryName { LabeledContent("Category", value: categoryName) }
            HStack {
                Text("Status")
                Spacer()
                Text(statusTitle)
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(statusColor)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(statusColor.opacity(0.12), in: Capsule())
            }
            if document.documentTypeRaw != nil || document.classificationConfidence > 0 {
                HStack(spacing: 10) {
                    ProgressView(value: min(max(document.classificationConfidence, 0), 1))
                        .tint(DoculetTheme.accent(scheme))
                        .accessibilityLabel("Recognition confidence")
                        .accessibilityValue("\(Int((document.classificationConfidence * 100).rounded())) percent")
                    Text("\(Int((document.classificationConfidence * 100).rounded()))% confidence")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                }
            }
            if let recognizedAt = document.recognizedAt {
                LabeledContent("Recognized", value: recognizedAt.formatted(date: .abbreviated, time: .shortened))
            }
        }
        .padding(18).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var metadataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Extracted details")
            if let value = metadata.personName { LabeledContent("Name", value: value) }
            if let value = metadata.organization { LabeledContent("Organization", value: value) }
            if let value = metadata.documentDate { LabeledContent("Date", value: value) }
            if let value = metadata.amount { LabeledContent("Amount", value: value) }
            if let value = metadata.documentNumber { LabeledContent("ID ending", value: String(value.suffix(4))) }
            if let value = metadata.assessmentYear { LabeledContent("Assessment year", value: value) }
        }
        .padding(18).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var fileCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("File")
            LabeledContent("Original filename", value: document.originalFilename)
            LabeledContent("Imported", value: document.importedAt.formatted(date: .long, time: .shortened))
            LabeledContent("Size", value: ByteCountFormatter.string(fromByteCount: document.fileSize, countStyle: .file))
            if document.isScannedDocument { LabeledContent("Source", value: "Scanned in Doculet") }
        }
        .padding(18).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var hasMetadata: Bool {
        metadata.personName != nil || metadata.organization != nil || metadata.documentDate != nil || metadata.amount != nil || metadata.documentNumber != nil || metadata.assessmentYear != nil
    }
    private var statusTitle: String {
        if document.isUnclassified { return "Unclassified" }
        if document.classificationNeedsReview { return "Needs Review" }
        return "Recognized"
    }
    private var statusColor: Color {
        if document.isUnclassified || document.classificationNeedsReview { return .orange }
        return DoculetTheme.accent(scheme)
    }
    private var fileSymbol: String {
        switch URL(fileURLWithPath: document.originalFilename).pathExtension.lowercased() {
        case "pdf": "doc.richtext"
        case "jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp": "photo"
        default: "doc.text"
        }
    }
    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
    }
    private func loadPreview() async {
        isLoadingPreview = true
        defer { isLoadingPreview = false }
        do {
            storedFileURL = try await library.resolveStoredFileURL(for: document)
            previewError = nil
        } catch {
            storedFileURL = nil
            previewError = error.localizedDescription
        }
    }
}
