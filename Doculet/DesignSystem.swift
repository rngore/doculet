import SwiftUI
import SwiftData

private struct ScaledDoculetFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    init(size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo style: Font.TextStyle) {
        self._size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    func doculetFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default, relativeTo style: Font.TextStyle = .body) -> some View {
        modifier(ScaledDoculetFont(size: size, weight: weight, design: design, relativeTo: style))
    }
}

enum DoculetTheme {
    static func background(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.09, green: 0.10, blue: 0.09) : Color(red: 0.965, green: 0.953, blue: 0.925) }
    static func surface(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.15, green: 0.16, blue: 0.15) : Color(red: 0.995, green: 0.990, blue: 0.972) }
    static func raised(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.19, green: 0.20, blue: 0.19) : .white }
    static func ink(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.93, green: 0.92, blue: 0.88) : Color(red: 0.16, green: 0.17, blue: 0.15) }
    static func secondaryInk(_ scheme: ColorScheme) -> Color { scheme == .dark ? Color(red: 0.67, green: 0.68, blue: 0.64) : Color(red: 0.47, green: 0.48, blue: 0.44) }
    static let green = Color(red: 0.27, green: 0.42, blue: 0.33)
    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.66, green: 0.79, blue: 0.67) : green
    }
    static let paleGreen = Color(red: 0.86, green: 0.90, blue: 0.82)
    static let line = Color(red: 0.78, green: 0.77, blue: 0.72)
}

struct PrimaryButtonStyle: ButtonStyle {
    var prominent = true
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .doculetFont(size: 16, weight: .semibold, design: .rounded, relativeTo: .headline)
            .foregroundStyle(prominent ? Color.white : DoculetTheme.ink(scheme))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .frame(minHeight: 52)
            .background(prominent ? DoculetTheme.green : DoculetTheme.raised(scheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(prominent ? .clear : DoculetTheme.line.opacity(0.35), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct SearchField: View {
    @Binding var text: String
    var placeholder = "Search your documents"
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(DoculetTheme.secondaryInk(scheme))
            TextField(placeholder, text: $text).textInputAutocapitalization(.never).autocorrectionDisabled()
                .doculetFont(size: 15, relativeTo: .body)
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(DoculetTheme.secondaryInk(scheme)) }
                .accessibilityLabel("Clear search")
            }
        }
        .font(.system(size: 15))
        .padding(.horizontal, 15).padding(.vertical, 14)
        .frame(minHeight: 48)
        .background(DoculetTheme.raised(scheme), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(DoculetTheme.line.opacity(0.3), lineWidth: 1))
    }
}

struct LibraryProgress: View {
    let value: Double
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ProgressView(value: min(max(value, 0), 1))
            .tint(DoculetTheme.accent(scheme))
            .accessibilityLabel("Library storage used")
            .accessibilityValue("\(Int((min(max(value, 0), 1) * 100).rounded())) percent")
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 17) {
            Image(systemName: symbol)
                .font(.system(size: 27, weight: .regular))
                .foregroundStyle(DoculetTheme.accent(scheme))
                .frame(width: 68, height: 68)
                .background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.18 : 0.72), in: Circle())
            VStack(spacing: 7) {
                Text(title).doculetFont(size: 20, weight: .semibold, design: .rounded, relativeTo: .title3).foregroundStyle(DoculetTheme.ink(scheme))
                Text(message).doculetFont(size: 15, relativeTo: .body).foregroundStyle(DoculetTheme.secondaryInk(scheme)).multilineTextAlignment(.center).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(PrimaryButtonStyle()).frame(maxWidth: 260).padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28).padding(.vertical, 34)
    }
}

struct DocumentCard: View {
    let document: StoredDocument
    var collections: [DocumentCollection] = []
    var onMoveToCollection: ((DocumentCollection?) -> Void)? = nil
    var onEditClassification: ((String?, String) -> Void)? = nil
    var onDelete: () -> Void
    @Environment(\.colorScheme) private var scheme
    @State private var showingEditor = false
    @State private var confirmingDeletion = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol(for: document.originalFilename))
                .font(.system(size: 19, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme))
                .frame(width: 48, height: 54).background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.18 : 0.65), in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 5) {
                Text(document.title).doculetFont(size: 16, weight: .semibold, relativeTo: .headline).foregroundStyle(DoculetTheme.ink(scheme)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Text("\(document.importedAt.formatted(date: .abbreviated, time: .omitted)) · \(formattedSize(document.fileSize))")
                    .font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).lineLimit(1)
                if let collection = document.collectionName {
                    Text(collection.uppercased()).font(.system(size: 10, weight: .semibold, design: .rounded)).tracking(0.7).foregroundStyle(DoculetTheme.accent(scheme))
                }
                if let typeName = document.documentTypeDisplayName ?? document.documentTypeRaw.flatMap({ DocumentType(rawValue: $0)?.displayName }) {
                    let category = document.categoryDisplayName ?? document.categoryRaw.flatMap(DocumentCategory.init(rawValue:))?.displayName ?? "Document"
                    Text("\(typeName.uppercased()) · \(category.uppercased()) · \(classificationDetail)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded)).tracking(0.45).foregroundStyle(DoculetTheme.accent(scheme)).lineLimit(1)
                } else if document.isUnclassified {
                    Text("UNCLASSIFIED FILE").font(.system(size: 10, weight: .semibold, design: .rounded)).tracking(0.7).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                } else if document.classificationNeedsReview {
                    Text("NEEDS REVIEW").font(.system(size: 10, weight: .semibold, design: .rounded)).tracking(0.7).foregroundStyle(.orange)
                }
            }
            Spacer(minLength: 0)
            Menu {
                if onEditClassification != nil {
                    Button { showingEditor = true } label: { Label("Edit type & filename", systemImage: "pencil") }
                }
                if let onMoveToCollection {
                    if !collections.isEmpty {
                        Menu("Move to collection") {
                            ForEach(collections) { collection in
                                Button {
                                    onMoveToCollection(collection)
                                } label: {
                                    if document.collectionName == collection.name {
                                        Label(collection.name, systemImage: "checkmark")
                                    } else {
                                        Text(collection.name)
                                    }
                                }
                            }
                        }
                    }
                    if document.collectionName != nil {
                        Button("Remove from collection", systemImage: "folder.badge.minus") {
                            onMoveToCollection(nil)
                        }
                    }
                }
                Button(role: .destructive) { confirmingDeletion = true } label: { Label("Delete document", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 18, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Document actions")
        }
        .padding(14)
        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(DoculetTheme.line.opacity(0.23), lineWidth: 1))
        .sheet(isPresented: $showingEditor) {
            DocumentClassificationEditor(document: document) { type, filename in
                onEditClassification?(type, filename)
            }
        }
        .confirmationDialog("Delete this document?", isPresented: $confirmingDeletion, titleVisibility: .visible) {
            Button("Delete document", role: .destructive, action: onDelete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The stored copy and its Doculet record will be removed. The original file is unchanged.")
        }
    }

    private var classificationDetail: String {
        if document.classificationSourceRaw == "manual" { return "EDITED" }
        return "\(Int((document.classificationConfidence * 100).rounded()))%"
    }

    private func symbol(for filename: String) -> String {
        switch URL(fileURLWithPath: filename).pathExtension.lowercased() {
        case "pdf": "doc.richtext"
        case "jpg", "jpeg", "png", "heic": "photo"
        default: "doc.text"
        }
    }
    private func formattedSize(_ bytes: Int64) -> String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
}

struct DocumentClassificationEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StoredDocumentType.displayName) private var customTypes: [StoredDocumentType]
    @State private var selectedType: String
    @State private var filename: String
    @State private var showingTypeForm = false
    @State private var editingTypeIdentifier: String?
    @State private var customName = ""
    @State private var customCategory = ""
    @State private var customAliases = ""
    @State private var formError: String?
    let document: StoredDocument
    var onSave: (String?, String) -> Void

    init(document: StoredDocument, onSave: @escaping (String?, String) -> Void) {
        self.document = document
        self.onSave = onSave
        _selectedType = State(initialValue: document.documentTypeIdentifierRaw ?? document.documentTypeRaw ?? "")
        _filename = State(initialValue: document.suggestedFilename.isEmpty ? document.originalFilename : document.suggestedFilename)
    }

    private var selectedCategoryName: String? {
        DocumentType(rawValue: selectedType)?.category.displayName ?? customTypes.first(where: { $0.identifier == selectedType })?.categoryDisplayName
    }
    private var metadata: ExtractedDocumentMetadata { .decode(document.metadataJSON) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Classification") {
                    Picker("Document type", selection: $selectedType) {
                        Text("Needs Review").tag("")
                        ForEach(DocumentType.allCases) { type in Text(type.displayName).tag(type.rawValue) }
                        if !customTypes.isEmpty {
                            Section("Custom types") {
                                ForEach(customTypes) { type in Text(type.displayName).tag(type.identifier) }
                            }
                        }
                    }
                    if let selectedCategoryName {
                        LabeledContent("Category", value: selectedCategoryName)
                    }
                    Button("Create Custom Document Type", systemImage: "plus") {
                        editingTypeIdentifier = nil
                        customName = ""
                        customCategory = ""
                        customAliases = ""
                        showingTypeForm = true
                    }
                    if let selected = customTypes.first(where: { $0.identifier == selectedType }) {
                        Button("Edit Custom Document Type", systemImage: "pencil") {
                            editingTypeIdentifier = selected.identifier
                            customName = selected.displayName
                            customCategory = selected.categoryDisplayName
                            customAliases = selected.aliases.joined(separator: ", ")
                            showingTypeForm = true
                        }
                    }
                }
                Section("Filename") {
                    TextField("Suggested filename", text: $filename)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Text("This changes the name shown in Doculet. The original file stays unchanged.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if hasMetadata {
                    Section("Recognized details") {
                        if let value = metadata.personName { LabeledContent("Name", value: value) }
                        if let value = metadata.organization { LabeledContent("Organization", value: value) }
                        if let value = metadata.documentDate { LabeledContent("Date", value: value) }
                        if let value = metadata.amount { LabeledContent("Amount", value: value) }
                        if let value = metadata.documentNumber { LabeledContent("ID ending", value: String(value.suffix(4))) }
                        if let value = metadata.assessmentYear { LabeledContent("Assessment year", value: value) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(DoculetTheme.background(scheme))
            .tint(DoculetTheme.accent(scheme))
            .navigationTitle("Edit document")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        onSave(selectedType.isEmpty ? nil : selectedType, filename)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(DoculetTheme.background(scheme))
        .alert("Custom document type", isPresented: Binding(get: { showingTypeForm }, set: { showingTypeForm = $0 })) {
            TextField("Document name", text: $customName)
            TextField("Category", text: $customCategory)
            TextField("Aliases, separated by commas", text: $customAliases)
            Button("Save") { saveCustomType() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(formError ?? "Add a name, category, and optional alternate terms. This type will be saved for future documents.")
        }
    }

    @Environment(\.colorScheme) private var scheme
    private var hasMetadata: Bool {
        metadata.personName != nil || metadata.organization != nil || metadata.documentDate != nil || metadata.amount != nil || metadata.documentNumber != nil || metadata.assessmentYear != nil
    }

    private func saveCustomType() {
        do {
            let taxonomy = DocumentTaxonomyService(context: modelContext)
            let aliases = customAliases.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            let record: StoredDocumentType
            if let editingTypeIdentifier, let current = customTypes.first(where: { $0.identifier == editingTypeIdentifier }) {
                try taxonomy.update(current, name: customName, category: customCategory, aliases: aliases)
                record = current
            } else {
                record = try taxonomy.create(name: customName, category: customCategory, aliases: aliases)
            }
            selectedType = record.identifier
            formError = nil
            showingTypeForm = false
        } catch {
            formError = error.localizedDescription
        }
    }
}

struct CollectionCard: View {
    let collection: DocumentCollection
    let documentCount: Int
    let progress: CollectionProgress
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "folder").font(.system(size: 19, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme))
                .frame(width: 48, height: 48).background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.18 : 0.65), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 5) {
                Text(collection.purpose.isEmpty ? collection.name : collection.purpose).doculetFont(size: 16, weight: .semibold, relativeTo: .headline).foregroundStyle(DoculetTheme.ink(scheme)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if progress.mandatoryCount == 0 {
                    Text("Add requirements to begin").font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                } else {
                    HStack(spacing: 7) {
                        ProgressView(value: progress.fraction).tint(DoculetTheme.accent(scheme)).frame(maxWidth: 94)
                        Text("\(progress.verifiedMandatoryCount) of \(progress.mandatoryCount) required")
                            .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).lineLimit(1)
                    }
                }
                Text("\(documentCount) \(documentCount == 1 ? "attached file" : "attached files")").font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(DoculetTheme.secondaryInk(scheme).opacity(0.6))
        }
        .padding(14)
        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(DoculetTheme.line.opacity(0.23), lineWidth: 1))
        .animation(.snappy(duration: 0.32), value: progress.fraction)
        .accessibilityHidden(true)
    }
}

struct ScreenHeader: View {
    @Environment(\.colorScheme) private var scheme
    let eyebrow: String
    let title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(eyebrow.uppercased()).font(.system(size: 11, weight: .semibold, design: .rounded)).tracking(1.4).foregroundStyle(DoculetTheme.accent(scheme))
            Text(title).doculetFont(size: 31, weight: .semibold, design: .rounded, relativeTo: .largeTitle).tracking(-0.7).foregroundStyle(DoculetTheme.ink(scheme)).fixedSize(horizontal: false, vertical: true)
        }
    }
}
