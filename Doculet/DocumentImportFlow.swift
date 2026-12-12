import QuickLook
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

struct DocumentImportFlow: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let viewModel: DocumentImportViewModel
    var onComplete: () -> Void

    @State private var showingPicker = false
    @State private var showingScanner = false
    @State private var previewURL: URL?

    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.phase {
                case .chooseSource: chooseSource
                case .preparing, .importing: progressView
                case .review: reviewFiles
                case .complete: completionView
                }
            }
            .background(DoculetTheme.background(scheme).ignoresSafeArea())
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(viewModel.phase == .complete ? "Done" : "Cancel") {
                        if viewModel.phase == .complete {
                            onComplete()
                            dismiss()
                        } else {
                            Task { await viewModel.cancelAndCleanUp(); dismiss() }
                        }
                    }
                    .foregroundStyle(DoculetTheme.accent(scheme))
                }
            }
        }
        .fileImporter(isPresented: $showingPicker, allowedContentTypes: [.pdf, .image, .item], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): viewModel.prepare(urls)
            case .failure(let error):
                let nsError = error as NSError
                if nsError.code != NSUserCancelledError {
                    viewModel.showError("The selected files couldn’t be opened. Please try again.")
                }
            }
        }
        .sheet(isPresented: $showingScanner) {
            DocumentScannerView(
                onScan: { data, name in
                    showingScanner = false
                    viewModel.prepareScannedPDF(data, filename: name)
                },
                onCancel: { showingScanner = false },
                onFailure: { message in
                    showingScanner = false
                    viewModel.showError(message)
                }
                )
                .ignoresSafeArea()
        }
        .quickLookPreview($previewURL)
        .alert("Import issue", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.dismissError() } }
        )) {
            Button("OK", role: .cancel) { viewModel.dismissError() }
        } message: { Text(viewModel.errorMessage ?? "") }
        .interactiveDismissDisabled()
        .sensoryFeedback(trigger: viewModel.phase) { _, newPhase in
            newPhase == .complete ? .success : nil
        }
        .animation(.snappy(duration: 0.28), value: viewModel.phase)
    }

    private var navigationTitle: String {
        switch viewModel.phase {
        case .chooseSource: "Add to Doculet"
        case .preparing: "Preparing files"
        case .review: "Review import"
        case .importing: "Importing"
        case .complete: "All set"
        }
    }

    private var chooseSource: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down.fill")
                        .font(.system(size: 30, weight: .regular)).foregroundStyle(DoculetTheme.accent(scheme))
                        .frame(width: 76, height: 76).background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.2 : 0.7), in: Circle())
                    Text("Bring your important files together.")
                        .font(.system(size: 25, weight: .semibold, design: .rounded)).tracking(-0.45)
                        .foregroundStyle(DoculetTheme.ink(scheme)).multilineTextAlignment(.center)
                    Text("Choose PDFs, images, or other files. You’ll be able to review them before adding anything.")
                        .font(.system(size: 15)).lineSpacing(4).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                        .multilineTextAlignment(.center).frame(maxWidth: 330)
                }
                .padding(.top, 34)

                VStack(spacing: 11) {
                    Button { showingPicker = true } label: {
                        ImportSourceRow(symbol: "folder", title: "Choose files", detail: "Browse Files · Select more than one", prominent: true)
                    }
                    .buttonStyle(.plain)
                    Button {
                        guard VNDocumentCameraViewController.isSupported else {
                            viewModel.showError("Document scanning isn’t available on this device.")
                            return
                        }
                        showingScanner = true
                    } label: {
                        ImportSourceRow(symbol: "viewfinder", title: "Scan documents", detail: "Capture one or more pages", prominent: false)
                    }
                    .buttonStyle(.plain)
                }

                HStack(alignment: .top, spacing: 11) {
                    Image(systemName: "lock.shield.fill").foregroundStyle(DoculetTheme.accent(scheme)).padding(.top, 1)
                    Text("Files are copied into protected local storage. Your originals stay unchanged, and nothing is uploaded.")
                        .font(.system(size: 13)).lineSpacing(3).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Spacer(minLength: 10)
            }
            .padding(.horizontal, 21).padding(.bottom, 25)
        }
    }

    private var progressView: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: viewModel.phase == .preparing ? "doc.viewfinder" : "lock.doc")
                .font(.system(size: 34, weight: .light)).foregroundStyle(DoculetTheme.accent(scheme))
                .frame(width: 82, height: 82).background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.2 : 0.7), in: Circle())
            Text(viewModel.phase == .preparing ? "Getting things ready" : "Saving to your vault")
                .font(.system(size: 23, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
            Text(viewModel.progressMessage).doculetFont(size: 14, relativeTo: .body).foregroundStyle(DoculetTheme.secondaryInk(scheme)).lineLimit(2).multilineTextAlignment(.center)
            ProgressView(value: viewModel.progress).tint(DoculetTheme.accent(scheme)).frame(maxWidth: 280)
                .accessibilityLabel("Import progress")
                .accessibilityValue("\(Int((viewModel.progress * 100).rounded())) percent · \(viewModel.progressMessage)")
            Text("Your files stay on this device.").font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
            Spacer()
        }
        .frame(maxWidth: .infinity).padding(24)
        .animation(.easeInOut(duration: 0.2), value: viewModel.progress)
    }

    private var reviewFiles: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("A quick look before they go in.")
                            .font(.system(size: 23, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                        Text("Tap a file to preview it. Duplicate files will be skipped.")
                            .font(.system(size: 14)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    }
                    .padding(.top, 17).padding(.bottom, 3)

                    ForEach(viewModel.files) { file in
                        StagedFileRow(file: file, preview: { previewURL = file.stagedURL }, remove: {
                            withAnimation(.snappy(duration: 0.22)) { viewModel.remove(file) }
                        })
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 20)
            }
            VStack(spacing: 9) {
                Button {
                    viewModel.importReviewedFiles()
                } label: {
                    if viewModel.importableCount == 0 {
                        Text("Skip duplicates")
                    } else {
                        Text("Import \(viewModel.importableCount) \(viewModel.importableCount == 1 ? "file" : "files")")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                if viewModel.duplicateCount > 0 {
                    Text("\(viewModel.duplicateCount) duplicate \(viewModel.duplicateCount == 1 ? "file" : "files") will be skipped")
                        .font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                }
            }
            .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 18)
            .background(DoculetTheme.background(scheme))
        }
    }

    private var completionView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 29, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 72, height: 72).background(DoculetTheme.green, in: Circle())
            Text(viewModel.importedCount == 0 ? "No new files added" : "Safely added")
                .font(.system(size: 25, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
            Text(completionMessage).font(.system(size: 15)).lineSpacing(4).foregroundStyle(DoculetTheme.secondaryInk(scheme)).multilineTextAlignment(.center)
                .frame(maxWidth: 300)
            if !viewModel.importedSummaries.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(viewModel.importedSummaries.prefix(4)) { summary in
                        HStack(spacing: 9) {
                            Image(systemName: summary.needsReview ? "questionmark.circle" : "checkmark.circle.fill")
                                .foregroundStyle(summary.needsReview ? Color.orange : DoculetTheme.accent(scheme))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(summary.classification).font(.system(size: 13, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                                Text(summary.filename).font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            if !summary.needsReview {
                                Text("\(Int((summary.confidence * 100).rounded()))%")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.accent(scheme))
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    if viewModel.importedSummaries.count > 4 {
                        Text("And \(viewModel.importedSummaries.count - 4) more")
                            .font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).frame(maxWidth: .infinity, alignment: .center)
                    }
                }
                .frame(maxWidth: 360).padding(.top, 3)
            }
            Spacer()
            Button("Done") { onComplete(); dismiss() }.buttonStyle(PrimaryButtonStyle()).padding(.bottom, 17)
        }
        .padding(24)
    }

    private var completionMessage: String {
        let imported = "\(viewModel.importedCount) \(viewModel.importedCount == 1 ? "file is" : "files are") now in your private vault."
        let duplicates = viewModel.duplicateCount == 0 ? "" : " \(viewModel.duplicateCount) duplicate \(viewModel.duplicateCount == 1 ? "was" : "were") skipped."
        return imported + duplicates
    }
}

private struct ImportSourceRow: View {
    @Environment(\.colorScheme) private var scheme
    let symbol: String
    let title: String
    let detail: String
    let prominent: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium)).foregroundStyle(prominent ? Color.white : DoculetTheme.accent(scheme))
                .frame(width: 48, height: 48).background(prominent ? Color.white.opacity(0.16) : DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.2 : 0.7), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(prominent ? .white : DoculetTheme.ink(scheme))
                Text(detail).font(.system(size: 12)).foregroundStyle(prominent ? Color.white.opacity(0.82) : DoculetTheme.secondaryInk(scheme))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(prominent ? Color.white.opacity(0.8) : DoculetTheme.secondaryInk(scheme))
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(prominent ? DoculetTheme.green : DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).stroke(prominent ? .clear : DoculetTheme.line.opacity(0.28), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
    }
}

private struct StagedFileRow: View {
    @Environment(\.colorScheme) private var scheme
    let file: StagedImportFile
    let preview: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: preview) {
                HStack(spacing: 12) {
                    Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme))
                        .frame(width: 46, height: 50).background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.2 : 0.68), in: RoundedRectangle(cornerRadius: 13))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(file.originalFilename).font(.system(size: 14, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme)).lineLimit(1)
                        Text("\((UTType(file.contentTypeIdentifier)?.localizedDescription ?? "File")) · \(ByteCountFormatter.string(fromByteCount: file.fileSize, countStyle: .file))")
                            .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).lineLimit(1)
                        if let duplicate = file.duplicateOfFilename {
                            Label("Duplicate of \(duplicate)", systemImage: "doc.on.doc")
                                .font(.system(size: 10, weight: .medium)).foregroundStyle(.orange).lineLimit(1)
                        } else if file.isUnclassified {
                            Label("Unclassified file · kept as-is", systemImage: "questionmark.folder")
                                .font(.system(size: 10, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).lineLimit(1)
                        } else if file.isScannedDocument {
                            Label("Scanned PDF", systemImage: "viewfinder")
                                .font(.system(size: 10, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: remove) {
                Image(systemName: "xmark.circle.fill").font(.system(size: 18)).foregroundStyle(DoculetTheme.secondaryInk(scheme).opacity(0.7))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel("Remove \(file.originalFilename) from import")
        }
        .padding(11).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).stroke(DoculetTheme.line.opacity(0.26), lineWidth: 1))
    }

    private var symbol: String {
        let type = UTType(file.contentTypeIdentifier)
        if type?.conforms(to: .pdf) == true { return "doc.richtext" }
        if type?.conforms(to: .image) == true { return "photo" }
        return "doc"
    }
}
