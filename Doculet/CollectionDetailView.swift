import SwiftUI

struct CollectionDetailView: View {
    @Environment(\.colorScheme) private var scheme
    let collection: DocumentCollection
    let library: LibraryViewModel
    @Binding var showingImporter: Bool
    @State private var showingRequirementEditor = false
    @State private var showingOnlineSearch = false
    @State private var shouldOpenCustomRequirement = false
    @State private var showingDocumentPicker = false
    @State private var showingExport = false
    @State private var pickerRequirementID: UUID?
    @State private var editingDocumentID: UUID?
    @State private var previewURL: URL?
    @State private var previewFilename = ""
    @State private var showingDocumentPreview = false

    private var requirements: [CollectionRequirement] { library.requirements(for: collection) }
    private var progress: CollectionProgress { library.progress(for: collection) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                progressCard
                Button { showingOnlineSearch = true } label: {
                    Label("Find requirements online", systemImage: "globe.americas.fill")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                        .frame(maxWidth: .infinity).padding(14)
                        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                if requirements.isEmpty {
                    EmptyStateView(
                        symbol: "checklist",
                        title: "Build your checklist",
                        message: "Add requirements from the organization or process you’re preparing for. Link the source and mark it checked when you’ve reviewed it.",
                        actionTitle: "Add a requirement"
                    ) { showingRequirementEditor = true }
                    .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 23, style: .continuous))
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Requirements").font(.system(size: 21, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                            Spacer()
                            Button { showingRequirementEditor = true } label: { Label("Add", systemImage: "plus") }
                                .font(.system(size: 13, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                        }
                        ForEach(requirements) { requirement in
                            requirementRow(requirement)
                        }
                    }
                }
                Text("Requirements can vary by issuer and situation. Check the linked source before relying on this checklist.")
                    .font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 3)
            }
            .padding(20).padding(.bottom, 24)
        }
        .background(DoculetTheme.background(scheme))
        .animation(.snappy(duration: 0.32), value: progress.fraction)
        .sensoryFeedback(.selection, trigger: progress.verifiedMandatoryCount)
        .navigationTitle(collection.purpose.isEmpty ? collection.name : collection.purpose)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingExport = true } label: { Image(systemName: "square.and.arrow.up").fontWeight(.semibold) }
                    .accessibilityLabel("Export collection")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingRequirementEditor = true } label: { Image(systemName: "plus").fontWeight(.semibold) }
                    .accessibilityLabel("Add requirement")
            }
        }
        .sheet(isPresented: $showingRequirementEditor) {
            CollectionRequirementEditor(customTypes: library.customDocumentTypes) { name, detail, typeIdentifiers, mandatory, sourceURL, expirationRelevant in
                library.addRequirement(to: collection, name: name, detail: detail, acceptedTypes: typeIdentifiers.compactMap(DocumentType.init(rawValue:)), acceptedTypeIdentifiers: typeIdentifiers, isMandatory: mandatory, sourceURL: sourceURL, expirationRelevant: expirationRelevant)
            }
        }
        .sheet(isPresented: $showingExport) {
            CollectionExportSheet(collection: collection, library: library)
        }
        .sheet(isPresented: $showingOnlineSearch, onDismiss: {
            if shouldOpenCustomRequirement {
                shouldOpenCustomRequirement = false
                showingRequirementEditor = true
            }
        }) {
            RequirementSearchSheet(purpose: collection.purpose.isEmpty ? collection.name : collection.purpose) { item in
                guard item.verificationStatus == "verified", !item.documentTypes.isEmpty,
                      item.documentTypes.count == item.acceptedDocumentTypes.count else { return false }
                let retrievedAt = ISO8601DateFormatter().date(from: item.lastRetrievedAt)
                return library.addRequirement(
                    to: collection,
                    name: item.name,
                    detail: item.description,
                    acceptedTypes: item.documentTypes,
                    isMandatory: item.mandatory,
                    sourceURL: item.sourceURL,
                    expirationRelevant: false,
                    allowDocumentReuse: item.allowDocumentReuse ?? false,
                    lastRetrievedAt: retrievedAt,
                    sourceTrustStatus: item.sourceStatus
                )
            } onUseCustomRequirements: {
                shouldOpenCustomRequirement = true
            }
        }
        .sheet(isPresented: $showingDocumentPicker) {
            if let requirement = requirements.first(where: { $0.id == pickerRequirementID }) {
                CollectionDocumentPicker(requirement: requirement, documents: library.documents, customTypes: library.customDocumentTypes, onImportNew: {
                    Task { @MainActor in
                        showingDocumentPicker = false
                        try? await Task.sleep(for: .milliseconds(350))
                        showingImporter = true
                    }
                }) { document in
                    library.attachDocument(document, to: requirement)
                }
            }
        }
        .sheet(isPresented: Binding(
            get: { editingDocumentID != nil },
            set: { if !$0 { editingDocumentID = nil } }
        )) {
            if let document = library.document(id: editingDocumentID) {
                DocumentClassificationEditor(document: document) { typeIdentifier, filename in
                    library.updateClassification(document, typeIdentifier: typeIdentifier, filename: filename)
                }
            }
        }
        .sheet(isPresented: $showingDocumentPreview) {
            if let previewURL {
                DocumentPreviewSheet(url: previewURL, filename: previewFilename)
            }
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(progress.isVerifiedComplete ? "Required items verified in Doculet" : "Preparation progress")
                        .font(.system(size: 18, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                    Text("\(progress.verifiedMandatoryCount) of \(progress.mandatoryCount) mandatory requirements matched and verified")
                        .font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                }
                Spacer(minLength: 0)
                Text("\(Int((progress.fraction * 100).rounded()))%")
                    .font(.system(size: 20, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.accent(scheme))
            }
            ProgressView(value: progress.fraction).tint(DoculetTheme.accent(scheme))
                .accessibilityLabel("Collection progress")
                .accessibilityValue("\(Int((progress.fraction * 100).rounded())) percent · \(progress.verifiedMandatoryCount) of \(progress.mandatoryCount) mandatory requirements verified")
        }
        .padding(18).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 21, style: .continuous))
    }

    @ViewBuilder
    private func requirementRow(_ requirement: CollectionRequirement) -> some View {
        let match = library.matches(for: collection).first { $0.requirementID == requirement.id }
        let matchedDocument = library.document(id: match?.documentID)
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(requirement.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                        if requirement.isMandatory { Text("REQUIRED").font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(0.4).foregroundStyle(DoculetTheme.secondaryInk(scheme)) }
                    }
                    if !requirement.details.isEmpty {
                        Text(requirement.details).font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 5)
                stateBadge(match?.state ?? .missing)
            }
            Text("Accepts: " + requirement.acceptedDocumentTypeIdentifiers.map(library.documentTypeName(for:)).joined(separator: ", "))
                .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
            if let matchedDocument {
                HStack(spacing: 6) {
                    Image(systemName: "doc.text.fill").foregroundStyle(DoculetTheme.accent(scheme))
                    Text(matchedDocument.originalFilename).lineLimit(1)
                    Spacer(minLength: 4)
                    Button("Preview") { Task { await previewDocument(matchedDocument) } }
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                    if match?.state == .needsVerification {
                        Button("Review") { editingDocumentID = matchedDocument.id }
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                    }
                }
                .font(.system(size: 12, weight: .medium)).foregroundStyle(DoculetTheme.ink(scheme))
                if let expiry = match?.expiresAt {
                    Text("Expiry date found: \(expiry.formatted(date: .abbreviated, time: .omitted))")
                        .font(.system(size: 11)).foregroundStyle(match?.state == .potentiallyExpired ? .orange : DoculetTheme.secondaryInk(scheme))
                }
            }
            if let source = requirement.sourceURL, let url = URL(string: source) {
                Link(destination: url) {
                    Label("Open requirement source", systemImage: "arrow.up.right.square")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme))
                }
                if let sourceRecord = library.source(for: requirement) {
                    let retrievalDate = sourceRecord.lastRetrievedAt ?? requirement.lastRetrievedAt
                    if let retrievalDate {
                        Text("Retrieved \(retrievalDate.formatted(date: .abbreviated, time: .omitted)) · \(sourceRecord.sourceTrustStatusRaw.capitalized) source")
                            .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    } else {
                        Text("User-provided source · not checked by Doculet")
                            .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    }
                }
            }
            HStack(spacing: 10) {
                Button(matchedDocument == nil ? "Attach document" : "Replace") {
                    pickerRequirementID = requirement.id
                    showingDocumentPicker = true
                }
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                Button("Import file") { showingImporter = true }
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                Spacer(minLength: 0)
                Menu {
                    Button {
                        library.verifyRequirement(requirement, checkedByUser: requirement.verificationStatus != .verifiedByUser)
                    } label: {
                        Label(requirement.verificationStatus == .verifiedByUser ? "Mark as unchecked" : (requirement.sourceURL == nil ? "I verified these criteria" : "I checked this source"), systemImage: "checkmark.seal")
                    }
                    if match?.isManual == true {
                        Button("Use automatic match", systemImage: "arrow.triangle.2.circlepath") { library.clearManualDocument(for: requirement) }
                    }
                    Button(role: .destructive) { library.deleteRequirement(requirement) } label: { Label("Delete requirement", systemImage: "trash") }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(DoculetTheme.secondaryInk(scheme)).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Requirement actions")
            }
            if requirement.verificationStatus == .unverified {
                Text("Source and criteria have not been checked yet.").font(.system(size: 11)).foregroundStyle(.orange)
            } else {
                Text("Checked by you · this is not issuer approval.").font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
            }
        }
        .padding(15).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).stroke(DoculetTheme.line.opacity(0.22), lineWidth: 1))
    }

    private func stateBadge(_ state: CollectionRequirementState) -> some View {
        let color: Color = switch state {
        case .matched: DoculetTheme.accent(scheme)
        case .missing: DoculetTheme.secondaryInk(scheme)
        case .needsVerification, .potentiallyExpired: .orange
        }
        return Text(state.title.uppercased())
            .font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(0.4)
            .foregroundStyle(color).padding(.horizontal, 9).padding(.vertical, 6)
            .background(color.opacity(0.11), in: Capsule())
            .contentTransition(.opacity)
    }

    private func previewDocument(_ document: StoredDocument) async {
        do {
            previewURL = try await library.resolveStoredFileURL(for: document)
            previewFilename = document.originalFilename
            showingDocumentPreview = true
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }
}

private struct CollectionRequirementEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var name = ""
    @State private var detail = ""
    @State private var sourceURL = ""
    @State private var selectedTypes = Set<String>()
    @State private var isMandatory = true
    @State private var expirationRelevant = false
    let customTypes: [StoredDocumentType]
    let onSave: (String, String, [String], Bool, String, Bool) -> Bool

    init(customTypes: [StoredDocumentType], onSave: @escaping (String, String, [String], Bool, String, Bool) -> Bool) {
        self.customTypes = customTypes
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Requirement") {
                    TextField("Name", text: $name)
                    TextField("Description", text: $detail, axis: .vertical).lineLimit(2...4)
                    Toggle("Mandatory", isOn: $isMandatory)
                    Toggle("Check for expiry", isOn: $expirationRelevant)
                }
                Section("Accepted document types") {
                    ForEach(DocumentType.allCases) { type in
                        Toggle(type.displayName, isOn: Binding(
                            get: { selectedTypes.contains(type.rawValue) },
                            set: { isOn in if isOn { selectedTypes.insert(type.rawValue) } else { selectedTypes.remove(type.rawValue) } }
                        ))
                    }
                    if !customTypes.isEmpty {
                        ForEach(customTypes) { type in
                            Toggle(type.displayName, isOn: Binding(
                                get: { selectedTypes.contains(type.identifier) },
                                set: { isOn in if isOn { selectedTypes.insert(type.identifier) } else { selectedTypes.remove(type.identifier) } }
                            ))
                        }
                    }
                }
                Section("Source (optional)") {
                    TextField("https://…", text: $sourceURL).textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                    Text("Requirements are not prefilled from general assumptions. Add an issuer source when available.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(DoculetTheme.background(scheme))
            .tint(DoculetTheme.accent(scheme))
            .navigationTitle("New requirement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") {
                        if onSave(name, detail, Array(selectedTypes), isMandatory, sourceURL, expirationRelevant) { dismiss() }
                    }
                    .fontWeight(.semibold).disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedTypes.isEmpty)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(DoculetTheme.background(scheme))
    }
}

private struct CollectionDocumentPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let requirement: CollectionRequirement
    let documents: [StoredDocument]
    let customTypes: [StoredDocumentType]
    let onImportNew: () -> Void
    let onSelect: (StoredDocument) -> Void
    @State private var searchText = ""
    @State private var selectedCategory = "all"
    @State private var selectedFileType = "all"
    @State private var selectedRecognition = "all"

    private var filteredDocuments: [StoredDocument] {
        documents.filter { document in
            let typeName = document.documentTypeDisplayName ?? document.documentTypeRaw.flatMap(DocumentType.init(rawValue:))?.displayName ?? ""
            let categoryRaw = document.categoryRaw ?? DocumentType(rawValue: document.documentTypeRaw ?? "")?.category.rawValue ?? "other"
            let extensionName = URL(fileURLWithPath: document.originalFilename).pathExtension.lowercased()
            guard selectedCategory == "all" || categoryRaw == selectedCategory else { return false }
            let imageExtensions = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp"]
            let matchesFileType = selectedFileType == "all"
                || (selectedFileType == "image" && imageExtensions.contains(extensionName))
                || (selectedFileType == "pdf" && extensionName == "pdf")
                || (selectedFileType == "other" && extensionName != "pdf" && !imageExtensions.contains(extensionName))
            guard matchesFileType else { return false }
            switch selectedRecognition {
            case "recognized": guard !document.classificationNeedsReview && !document.isUnclassified else { return false }
            case "review": guard document.classificationNeedsReview else { return false }
            case "unclassified": guard document.isUnclassified else { return false }
            default: break
            }
            guard !searchText.isEmpty else { return true }
            return [document.title, document.originalFilename, document.suggestedFilename, typeName, document.categoryDisplayName ?? categoryRaw]
                .contains { $0.localizedCaseInsensitiveContains(searchText) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if filteredDocuments.isEmpty {
                    EmptyStateView(symbol: "doc.text", title: documents.isEmpty ? "No vault documents" : "No matching documents", message: documents.isEmpty ? "Import a file first, then attach it to this requirement." : "Adjust search or filters, or import a new file.")
                } else {
                    List(filteredDocuments) { document in
                        Button {
                            onSelect(document)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "doc.text").foregroundStyle(DoculetTheme.accent(scheme))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(document.title).font(.system(size: 15, weight: .medium)).foregroundStyle(DoculetTheme.ink(scheme))
                                    let typeName = document.documentTypeDisplayName ?? document.documentTypeRaw.flatMap(DocumentType.init(rawValue:))?.displayName ?? "Unclassified / needs review"
                                    let extensionName = URL(fileURLWithPath: document.originalFilename).pathExtension.uppercased()
                                    Text("\(typeName) · \(extensionName.isEmpty ? "FILE" : extensionName) · \(document.classificationNeedsReview ? "Needs Review" : "Recognized")")
                                        .font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                                }
                                Spacer()
                                if let identifier = document.documentTypeIdentifierRaw ?? document.documentTypeRaw, requirement.acceptedDocumentTypeIdentifiers.contains(identifier), !document.classificationNeedsReview {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(DoculetTheme.accent(scheme))
                                } else {
                                    Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Name or document type")
            .safeAreaInset(edge: .top) {
                HStack(spacing: 8) {
                    Picker("Category", selection: $selectedCategory) {
                        Text("All categories").tag("all")
                        ForEach(Array(Set(documents.compactMap(\.categoryRaw))).sorted(), id: \.self) { raw in
                            Text(customTypes.first(where: { $0.categoryRaw == raw })?.categoryDisplayName ?? DocumentCategory(rawValue: raw)?.displayName ?? raw.capitalized).tag(raw)
                        }
                    }.pickerStyle(.menu)
                    Picker("File type", selection: $selectedFileType) {
                        Text("All files").tag("all")
                        Text("Images").tag("image")
                        Text("PDF").tag("pdf")
                        Text("Other").tag("other")
                    }.pickerStyle(.menu)
                    Picker("Recognition", selection: $selectedRecognition) {
                        Text("All statuses").tag("all")
                        Text("Recognized").tag("recognized")
                        Text("Needs Review").tag("review")
                        Text("Unclassified").tag("unclassified")
                    }.pickerStyle(.menu)
                }
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(DoculetTheme.background(scheme))
            }
            .navigationTitle("Attach document")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Import new", action: onImportNew) }
                ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(DoculetTheme.background(scheme))
    }
}
