import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("appearance") private var appearance = "system"
    @State private var library: LibraryViewModel?
    @State private var importViewModel: DocumentImportViewModel?
    @State private var fileStorage = FileStorageService()
    @State private var showingImporter = false
    @State private var selectedTab: AppTab = .home

    var body: some View {
        Group {
            if hasCompletedOnboarding, let library {
                MainTabView(library: library, selectedTab: $selectedTab, showingImporter: $showingImporter)
                    .transition(.opacity)
                    .alert("Doculet", isPresented: Binding(
                        get: { library.errorMessage != nil },
                        set: { if !$0 { library.errorMessage = nil } }
                    )) {
                        Button("OK", role: .cancel) { library.errorMessage = nil }
                    } message: { Text(library.errorMessage ?? "") }
            } else {
                OnboardingView(onFinish: finishOnboarding) {
                    finishOnboarding()
                    showingImporter = true
                }
                .transition(.opacity)
            }
        }
        .background(DoculetTheme.background(colorScheme).ignoresSafeArea())
        .preferredColorScheme(preferredScheme)
        .task {
            if library == nil {
                try? await fileStorage.discardAllStaged()
                library = LibraryViewModel(context: modelContext, store: fileStorage)
            }
            if importViewModel == nil { importViewModel = DocumentImportViewModel(context: modelContext, storage: fileStorage) }
        }
        .sheet(isPresented: $showingImporter) {
            if let importViewModel {
                DocumentImportFlow(viewModel: importViewModel) { library?.refresh() }
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
        .onChange(of: showingImporter) { _, isShowing in
            if isShowing { importViewModel?.resetForNewImport() }
        }
        .animation(.easeInOut(duration: 0.3), value: hasCompletedOnboarding)
    }

    @Environment(\.colorScheme) private var colorScheme
    private var preferredScheme: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private func finishOnboarding() { hasCompletedOnboarding = true }
}

private struct MainTabView: View {
    @Environment(\.colorScheme) private var scheme
    let library: LibraryViewModel
    @Binding var selectedTab: AppTab
    @Binding var showingImporter: Bool

    var body: some View {
        TabView(selection: $selectedTab) {
    NavigationStack { HomeView(library: library, showingImporter: $showingImporter) }
                .tabItem { Label(AppTab.home.title, systemImage: AppTab.home.symbol) }.tag(AppTab.home)
            NavigationStack { VaultView(library: library, showingImporter: $showingImporter) }
                .tabItem { Label(AppTab.vault.title, systemImage: AppTab.vault.symbol) }.tag(AppTab.vault)
            NavigationStack { CollectionsView(library: library, showingImporter: $showingImporter) }
                .tabItem { Label(AppTab.collections.title, systemImage: AppTab.collections.symbol) }.tag(AppTab.collections)
            NavigationStack { SettingsView(library: library) }
                .tabItem { Label(AppTab.settings.title, systemImage: AppTab.settings.symbol) }.tag(AppTab.settings)
        }
        .tint(DoculetTheme.accent(scheme))
        .toolbarBackground(DoculetTheme.surface(scheme), for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .sensoryFeedback(.selection, trigger: selectedTab)
    }
}

private struct HomeView: View {
    @Environment(\.colorScheme) private var scheme
    let library: LibraryViewModel
    @Binding var showingImporter: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 27) {
                ScreenHeader(eyebrow: "A quieter kind of organized", title: "Good to have\nyou here.")
                    .padding(.top, 19)

                if library.documents.isEmpty {
                    EmptyStateView(
                        symbol: "tray.and.arrow.down",
                        title: "Your vault starts here",
                        message: "Bring in a document when you’re ready. Your files are kept privately on this device.",
                        actionTitle: "Import a document"
                    ) { showingImporter = true }
                    .padding(.top, 7)
                    .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                } else {
                    HStack(spacing: 12) {
                        SummaryTile(value: "\(library.documents.count)", label: "Documents", symbol: "doc.text")
                        SummaryTile(value: "\(library.collections.count)", label: "Collections", symbol: "folder")
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Recently added").font(.system(size: 21, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                            Spacer()
                        }
                        ForEach(library.documents.prefix(3)) { document in
                            DocumentCard(document: document, collections: library.collections, onMoveToCollection: { library.move(document, to: $0) }, onEditClassification: { typeIdentifier, filename in
                                library.updateClassification(document, typeIdentifier: typeIdentifier, filename: filename)
                            }) {
                                withAnimation(.easeInOut(duration: 0.2)) { library.delete(document) }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Made for peace of mind").font(.system(size: 18, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "lock.fill").foregroundStyle(DoculetTheme.accent(scheme)).padding(.top, 2)
                        Text("Documents are copied into Doculet’s private local storage. The originals you choose remain unchanged.")
                            .font(.system(size: 14)).lineSpacing(3).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            .padding(.horizontal, 21).padding(.bottom, 30)
        }
        .background(DoculetTheme.background(scheme))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingImporter = true } label: { Image(systemName: "plus").fontWeight(.semibold) }
                    .accessibilityLabel("Import documents")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SummaryTile: View {
    @Environment(\.colorScheme) private var scheme
    let value: String
    let label: String
    let symbol: String
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: symbol).foregroundStyle(DoculetTheme.accent(scheme)).font(.system(size: 17, weight: .medium))
            Text(value).doculetFont(size: 27, weight: .semibold, design: .rounded, relativeTo: .title2).foregroundStyle(DoculetTheme.ink(scheme)).contentTransition(.numericText())
            Text(label).font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(17)
        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .animation(.snappy(duration: 0.25), value: value)
    }
}

private struct VaultView: View {
    @Environment(\.colorScheme) private var scheme
    let library: LibraryViewModel
    @Binding var showingImporter: Bool
    @State private var vault = DocumentVaultViewModel()
    @State private var showingFilters = false
    @State private var confirmingBulkDelete = false

    private var matchingDocuments: [StoredDocument] { vault.matchingDocuments(from: library.documents) }
    private var selectedVisibleCount: Int { vault.selectedVisibleDocuments(from: library.documents).count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 21) {
                ScreenHeader(eyebrow: "Your private library", title: "Vault").padding(.top, 19)
                SearchField(text: $vault.searchText)
                HStack(spacing: 10) {
                    Button { showingFilters = true } label: {
                        Label(vault.hasActiveFilters ? "Filters on" : "Filter & sort", systemImage: "slider.horizontal.3")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(vault.hasActiveFilters ? DoculetTheme.accent(scheme) : DoculetTheme.ink(scheme))
                            .padding(.horizontal, 13).padding(.vertical, 10)
                            .background(DoculetTheme.surface(scheme), in: Capsule())
                    }
                    if vault.isSelecting {
                        Button(matchingDocuments.count == vault.selectedIDs.count ? "Clear all" : "Select all") {
                            if matchingDocuments.count == vault.selectedVisibleDocuments(from: library.documents).count { vault.clearSelectedIDs() }
                            else { vault.selectAllVisible(from: library.documents) }
                        }
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme))
                    } else {
                        Button("Select") { withAnimation(.easeInOut(duration: 0.18)) { vault.isSelecting = true } }
                            .font(.system(size: 13, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    }
                    Spacer()
                    Text("\(matchingDocuments.count) \(matchingDocuments.count == 1 ? "item" : "items")")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                }
                if library.isLoading && library.documents.isEmpty {
                    VStack(spacing: 12) { ProgressView().tint(DoculetTheme.accent(scheme)); Text("Loading your vault…").font(.system(size: 14)).foregroundStyle(DoculetTheme.secondaryInk(scheme)) }
                        .frame(maxWidth: .infinity).padding(.vertical, 48)
                } else if library.errorMessage != nil && library.documents.isEmpty {
                    EmptyStateView(symbol: "exclamationmark.arrow.circlepath", title: "Vault unavailable", message: "Your documents couldn’t be loaded.", actionTitle: "Try again") { library.refresh() }
                        .padding(.top, 20)
                } else if matchingDocuments.isEmpty {
                    EmptyStateView(
                        symbol: library.documents.isEmpty ? "doc.text" : "magnifyingglass",
                        title: library.documents.isEmpty ? "Nothing in your vault yet" : "No documents match",
                        message: library.documents.isEmpty ? "Imported documents will be easy to find here." : "Try another search or clear the current filters.",
                        actionTitle: library.documents.isEmpty ? "Import documents" : "Clear search & filters"
                    ) {
                        if library.documents.isEmpty { showingImporter = true }
                        else { vault.clearFilters() }
                    }
                    .frame(maxWidth: .infinity).padding(.top, 22)
                } else {
                    ForEach(vault.groups(from: library.documents)) { group in
                        VStack(alignment: .leading, spacing: 11) {
                            HStack {
                                Text(group.displayName).font(.system(size: 18, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                                Spacer()
                                Text("\(group.documents.count)").font(.system(size: 12, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                            }
                            LazyVStack(spacing: 9) {
                                ForEach(group.documents) { document in
                                    if vault.isSelecting {
                                        Button { withAnimation(.easeInOut(duration: 0.16)) { vault.toggleSelection(for: document) } } label: {
                                            VaultDocumentRow(document: document, selected: vault.selectedIDs.contains(document.id), isSelecting: true)
                                        }.buttonStyle(.plain)
                                    } else {
                                        NavigationLink { DocumentDetailView(document: document, library: library) } label: {
                                            VaultDocumentRow(document: document, selected: false, isSelecting: false)
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 21).padding(.bottom, 30)
        }
        .background(DoculetTheme.background(scheme))
        .animation(.snappy(duration: 0.24), value: library.documents.count)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingImporter = true } label: { Image(systemName: "plus").fontWeight(.semibold) }.accessibilityLabel("Import documents")
            }
            ToolbarItem(placement: .topBarLeading) {
                if vault.isSelecting {
                    Button("Done") { withAnimation(.easeInOut(duration: 0.18)) { vault.clearSelection() } }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingFilters) {
            VaultFilterSheet(category: $vault.selectedCategoryRaw, categoryOptions: vault.categoryOptions(from: library.documents), recognition: $vault.recognitionFilter, sort: $vault.sortOrder)
        }
        .safeAreaInset(edge: .bottom) {
            if vault.isSelecting && selectedVisibleCount > 0 {
                HStack {
                    Text("\(selectedVisibleCount) selected").font(.system(size: 14, weight: .semibold))
                    Spacer()
                    Button(role: .destructive) { confirmingBulkDelete = true } label: { Label("Delete", systemImage: "trash") }
                        .font(.system(size: 14, weight: .semibold))
                }
                .padding(.horizontal, 20).padding(.vertical, 13)
                .background(.regularMaterial)
            }
        }
        .confirmationDialog("Delete \(selectedVisibleCount) documents?", isPresented: $confirmingBulkDelete, titleVisibility: .visible) {
            Button("Delete \(selectedVisibleCount) documents", role: .destructive) {
                Task {
                    let removed = await library.deleteDocuments(vault.selectedVisibleDocuments(from: library.documents))
                    if removed { vault.clearSelection() }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Their stored copies and Doculet records will be removed. The original files are unchanged.")
        }
        .sensoryFeedback(.selection, trigger: vault.selectedIDs.count)
        .animation(.snappy(duration: 0.24), value: matchingDocuments.map(\.id))
    }
}

private struct VaultDocumentRow: View {
    @Environment(\.colorScheme) private var scheme
    let document: StoredDocument
    let selected: Bool
    let isSelecting: Bool

    private var type: DocumentType? { (document.documentTypeIdentifierRaw ?? document.documentTypeRaw).flatMap(DocumentType.init(rawValue:)) }
    private var category: DocumentCategory? { document.categoryRaw.flatMap(DocumentCategory.init(rawValue:)) ?? type?.category }
    private var typeName: String? { document.documentTypeDisplayName ?? type?.displayName }
    private var categoryName: String? { document.categoryDisplayName ?? category?.displayName }

    var body: some View {
        HStack(spacing: 12) {
            if isSelecting {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20)).foregroundStyle(selected ? DoculetTheme.accent(scheme) : DoculetTheme.secondaryInk(scheme))
            }
            Image(systemName: fileSymbol)
                .font(.system(size: 17, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme))
                .frame(width: 43, height: 47).background(DoculetTheme.paleGreen.opacity(scheme == .dark ? 0.18 : 0.65), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(document.title).doculetFont(size: 15, weight: .semibold, relativeTo: .headline).foregroundStyle(DoculetTheme.ink(scheme)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Text("\(typeName ?? (document.isUnclassified ? "Unclassified file" : "Needs Review")) · \(document.importedAt.formatted(date: .abbreviated, time: .omitted)) · \(ByteCountFormatter.string(fromByteCount: document.fileSize, countStyle: .file))")
                    .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).lineLimit(1)
                if document.classificationNeedsReview || document.isUnclassified {
                    Text(document.isUnclassified ? "UNCLASSIFIED" : "NEEDS REVIEW")
                        .font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(0.6)
                        .foregroundStyle(.orange)
                } else if let categoryName {
                    Text("\(categoryName.uppercased()) · \(Int((document.classificationConfidence * 100).rounded()))% CONFIDENCE")
                        .font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(0.45).foregroundStyle(DoculetTheme.accent(scheme)).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if !selected { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(DoculetTheme.secondaryInk(scheme).opacity(0.6)) }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).stroke(DoculetTheme.line.opacity(0.22), lineWidth: 1))
        .contentShape(Rectangle())
    }

    private var fileSymbol: String {
        switch URL(fileURLWithPath: document.originalFilename).pathExtension.lowercased() {
        case "pdf": "doc.richtext"
        case "jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp": "photo"
        default: "doc.text"
        }
    }
}

private struct VaultFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Binding var category: String?
    let categoryOptions: [DocumentCategoryOption]
    @Binding var recognition: DocumentRecognitionFilter
    @Binding var sort: DocumentSortOrder

    var body: some View {
        NavigationStack {
            Form {
                Section("Category") {
                    Picker("Category", selection: $category) {
                        Text("All categories").tag(nil as String?)
                        ForEach(categoryOptions) { option in Text(option.displayName).tag(Optional(option.rawValue)) }
                    }
                }
                Section("Recognition status") {
                    Picker("Status", selection: $recognition) {
                        ForEach(DocumentRecognitionFilter.allCases) { value in Text(value.title).tag(value) }
                    }
                }
                Section("Sort by") {
                    Picker("Order", selection: $sort) {
                        ForEach(DocumentSortOrder.allCases) { value in Text(value.title).tag(value) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(DoculetTheme.background(scheme))
            .tint(DoculetTheme.accent(scheme))
            .navigationTitle("Filter & sort")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") { category = nil; recognition = .all; sort = .newest }
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.fontWeight(.semibold) }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(DoculetTheme.background(scheme))
    }
}

private struct CollectionsView: View {
    @Environment(\.colorScheme) private var scheme
    let library: LibraryViewModel
    @Binding var showingImporter: Bool
    @State private var showingNewCollection = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 21) {
                ScreenHeader(eyebrow: "Group things your way", title: "Collections").padding(.top, 19)
                if library.collections.isEmpty {
                    EmptyStateView(symbol: "folder.badge.plus", title: "A place for everything", message: "Create a collection to group related documents together.", actionTitle: "Create a collection") { showingNewCollection = true }
                        .padding(.top, 13).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                } else {
                    LazyVStack(spacing: 11) {
                        ForEach(library.collections) { collection in
                            HStack(spacing: 7) {
                                NavigationLink {
                                    CollectionDetailView(collection: collection, library: library, showingImporter: $showingImporter)
                                } label: {
                                    CollectionCard(collection: collection, documentCount: Set(library.matches(for: collection).compactMap(\.documentID)).count, progress: library.progress(for: collection))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(collection.purpose.isEmpty ? collection.name : collection.purpose)
                                .accessibilityValue(library.progress(for: collection).mandatoryCount == 0 ? "No requirements yet" : "\(library.progress(for: collection).verifiedMandatoryCount) of \(library.progress(for: collection).mandatoryCount) mandatory requirements verified")
                                .accessibilityHint("Opens collection details")
                                Menu {
                                    Button(role: .destructive) { withAnimation(.easeInOut(duration: 0.2)) { library.delete(collection) } } label: {
                                        Label("Delete collection", systemImage: "trash")
                                    }
                                } label: {
                                    Image(systemName: "ellipsis").font(.system(size: 16, weight: .medium))
                                        .foregroundStyle(DoculetTheme.secondaryInk(scheme)).frame(width: 44, height: 44).contentShape(Rectangle())
                                }
                                .accessibilityLabel("Actions for \(collection.purpose.isEmpty ? collection.name : collection.purpose)")
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 21).padding(.bottom, 30)
        }
        .background(DoculetTheme.background(scheme))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingNewCollection = true } label: { Image(systemName: "plus").fontWeight(.semibold) }.accessibilityLabel("Create collection")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingNewCollection) {
            NewCollectionSheet(onPassport: { library.createPassportCollection() }, onCustom: { library.createCollection(purpose: $0) })
        }
        .animation(.snappy(duration: 0.24), value: library.collections.map(\.id))
    }
}

private struct NewCollectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var name = ""
    var onPassport: () -> Void
    var onCustom: (String) -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 15) {
                Text("Start with a local checklist or create your own collection.").font(.system(size: 16)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                Button(action: { onPassport(); dismiss() }) {
                    HStack(spacing: 13) {
                        Image(systemName: "airplane.passport.fill").font(.system(size: 20)).foregroundStyle(DoculetTheme.accent(scheme))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Indian Passport Application").font(.system(size: 15, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                            Text("Fresh · Adult · Normal · Works offline").font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    }.padding(15).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 16))
                }.buttonStyle(.plain)
                Text("Create Custom Collection").font(.system(size: 14, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme)).padding(.top, 3)
                TextField("For example, University Admission", text: $name)
                    .font(.system(size: 17)).padding(15)
                    .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 15))
                    .overlay(RoundedRectangle(cornerRadius: 15).stroke(DoculetTheme.line.opacity(0.35), lineWidth: 1))
                    .submitLabel(.done).onSubmit(create)
                Text("Add as many requirements as you need, choose accepted document types, and attach existing vault files.")
                    .font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).fixedSize(horizontal: false, vertical: true)
                Button("Create Custom Collection", action: create).buttonStyle(PrimaryButtonStyle()).disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).opacity(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
                Spacer()
            }
            .padding(22).background(DoculetTheme.background(scheme).ignoresSafeArea())
            .navigationTitle("New collection").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { dismiss() }.foregroundStyle(DoculetTheme.accent(scheme)) } }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(DoculetTheme.background(scheme))
    }

    private func create() { onCustom(name); dismiss() }
}

private struct SettingsView: View {
    @Environment(\.colorScheme) private var scheme
    let library: LibraryViewModel
    @AppStorage("appearance") private var appearance = "system"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 21) {
                ScreenHeader(eyebrow: "Make it feel like yours", title: "Settings").padding(.top, 19)
                VStack(alignment: .leading, spacing: 15) {
                    Label("Appearance", systemImage: "circle.lefthalf.filled")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                    Picker("Appearance", selection: $appearance) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                    .pickerStyle(.segmented)
                    Text("Doculet follows your preference across every screen.").font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                }
                .padding(17).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 19, style: .continuous))

                VStack(alignment: .leading, spacing: 14) {
                    Label("On this device", systemImage: "lock.shield")
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                    Text("Your documents are stored locally in Doculet. They aren’t sent anywhere.")
                        .font(.system(size: 14)).lineSpacing(4).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    Divider().overlay(DoculetTheme.line.opacity(0.35))
                    HStack {
                        Text("Library")
                        Spacer()
                        Text("\(library.documents.count) \(library.documents.count == 1 ? "document" : "documents")")
                    }.font(.system(size: 14)).foregroundStyle(DoculetTheme.ink(scheme))
                }
                .padding(17).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            }
            .padding(.horizontal, 21).padding(.bottom, 30)
        }
        .background(DoculetTheme.background(scheme))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    ContentView().modelContainer(for: [StoredDocument.self, DocumentCollection.self, CollectionRequirement.self, RequirementSource.self, CollectionDocumentMatch.self], inMemory: true)
}
