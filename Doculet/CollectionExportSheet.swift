import SwiftUI
import UIKit

struct CollectionExportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var model: CollectionExportViewModel
    @State private var shareResult: CollectionExportResult?
    @State private var isSharing = false
    @State private var showErrorAlert = false

    init(collection: DocumentCollection, library: LibraryViewModel) {
        _model = State(initialValue: CollectionExportViewModel(collection: collection, library: library))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        intro
                        formatPicker
                        if model.format == .combinedPDF {
                            Toggle(isOn: $model.includeImagesAsPDFPages) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Include images as PDF pages").font(.system(size: 15, weight: .medium))
                                    Text("Unsupported files remain available in ZIP exports.").font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                                }
                            }
                            .tint(DoculetTheme.accent(scheme))
                        }
                        documentPicker
                        if let progress = model.progressMessage {
                            HStack(spacing: 10) { ProgressView().tint(DoculetTheme.accent(scheme)); Text(progress).font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme)) }
                                .padding(.vertical, 6)
                        }
                    }
                    .padding(20)
                }
                footer
            }
            .background(DoculetTheme.background(scheme))
            .navigationTitle("Export collection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Close") { dismiss() }.disabled(model.isExporting) }
            }
            .sheet(isPresented: $isSharing, onDismiss: finishSharing) {
                if let shareResult { CollectionActivitySheet(items: shareResult.shareURLs) }
            }
            .alert("Export couldn’t be prepared", isPresented: $showErrorAlert) {
                Button("OK", role: .cancel) { }
            } message: { Text(model.errorMessage ?? "Please try again.") }
            .sensoryFeedback(.selection, trigger: model.selectedCount)
        }
        .tint(DoculetTheme.accent(scheme))
        .presentationDragIndicator(.visible)
        .presentationBackground(DoculetTheme.background(scheme))
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("A clear handoff, ready to share.")
                .font(.system(size: 23, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
            Text("Choose matched documents, then use the arrows to set their order. Missing requirements appear in the summary only.")
                .font(.system(size: 14)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var formatPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("FORMAT")
            ForEach(CollectionExportFormat.allCases) { format in
                Button { withAnimation(.easeInOut(duration: 0.18)) { model.format = format } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: symbol(for: format)).font(.system(size: 16, weight: .medium)).frame(width: 32, height: 32)
                            .foregroundStyle(model.format == format ? DoculetTheme.accent(scheme) : DoculetTheme.secondaryInk(scheme))
                            .background((model.format == format ? DoculetTheme.accent(scheme) : DoculetTheme.line).opacity(0.11), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(format.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                            Text(format.detail).font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).multilineTextAlignment(.leading)
                        }
                        Spacer()
                        if model.format == format { Image(systemName: "checkmark.circle.fill").foregroundStyle(DoculetTheme.accent(scheme)) }
                    }
                    .padding(13).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(model.format == format ? DoculetTheme.accent(scheme).opacity(0.45) : DoculetTheme.line.opacity(0.2), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.format == format ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private var documentPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionTitle("MATCHED DOCUMENTS")
                Spacer()
                Text("\(model.selectedCount) selected").font(.system(size: 12, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
            }
            if model.choices.isEmpty {
                EmptyStateView(symbol: "doc.text", title: "No matched documents", message: "Matched files will appear here. Missing items are listed in the exported summary without adding an attachment.")
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(model.choices.enumerated()), id: \.element.id) { index, choice in
                        HStack(spacing: 11) {
                            Button { withAnimation(.easeInOut(duration: 0.16)) { model.toggle(choice.id) } } label: {
                                Image(systemName: choice.isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 21)).foregroundStyle(choice.isSelected ? DoculetTheme.accent(scheme) : DoculetTheme.secondaryInk(scheme))
                            }.buttonStyle(.plain).accessibilityLabel(choice.isSelected ? "Remove \(choice.document.originalFilename) from export" : "Include \(choice.document.originalFilename)")
                            VStack(alignment: .leading, spacing: 3) {
                                Text(choice.document.originalFilename).font(.system(size: 14, weight: .medium)).foregroundStyle(DoculetTheme.ink(scheme)).lineLimit(1)
                                Text(choice.document.documentTypeRaw.flatMap(DocumentType.init(rawValue:))?.displayName ?? "Unclassified file")
                                    .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                            }
                            Spacer(minLength: 4)
                            HStack(spacing: 3) {
                                Button { withAnimation(.easeInOut(duration: 0.18)) { model.move(choice.id, offset: -1) } } label: {
                                    Image(systemName: "arrow.up").frame(width: 36, height: 44).contentShape(Rectangle())
                                }
                                .disabled(index == 0 || model.isExporting)
                                .accessibilityLabel("Move \(choice.document.originalFilename) earlier")
                                Button { withAnimation(.easeInOut(duration: 0.18)) { model.move(choice.id, offset: 1) } } label: {
                                    Image(systemName: "arrow.down").frame(width: 36, height: 44).contentShape(Rectangle())
                                }
                                .disabled(index == model.choices.count - 1 || model.isExporting)
                                .accessibilityLabel("Move \(choice.document.originalFilename) later")
                            }
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                        }
                        .padding(.horizontal, 13).padding(.vertical, 12)
                        if choice.id != model.choices.last?.id { Divider().padding(.leading, 45) }
                    }
                }
                .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Button {
                Task {
                    do {
                        shareResult = try await model.export()
                        isSharing = true
                    } catch { showErrorAlert = true }
                }
            } label: {
                HStack(spacing: 8) {
                    if model.isExporting { ProgressView().tint(.white) } else { Image(systemName: "square.and.arrow.up") }
                    Text(model.isExporting ? "Preparing export…" : "Prepare and share")
                }
                .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: 52)
                .background(DoculetTheme.green, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .disabled(model.isExporting || (model.format == .originalFiles && model.selectedCount == 0))
            Text("Only selected matched files are attached. Your originals stay unchanged.")
                .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 10)
        .background(DoculetTheme.background(scheme))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.system(size: 10, weight: .semibold, design: .rounded)).tracking(0.9).foregroundStyle(DoculetTheme.secondaryInk(scheme))
    }

    private func symbol(for format: CollectionExportFormat) -> String {
        switch format { case .combinedPDF: "doc.richtext"; case .zipArchive: "archivebox"; case .originalFiles: "doc.on.doc" }
    }

    private func finishSharing() {
        guard let shareResult else { return }
        model.cleanup(shareResult)
        self.shareResult = nil
        dismiss()
    }
}

private struct CollectionActivitySheet: UIViewControllerRepresentable {
    let items: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) { }
}
