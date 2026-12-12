import SwiftUI

struct RequirementSearchSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var viewModel = RequirementSearchViewModel()
    @State private var query: String
    @State private var country = "India"
    @State private var domain: RequirementSearchDomain = .government
    @State private var panRoute = ""
    @State private var panApplicantCategory = ""
    @State private var selectedRequirementIDs = Set<String>()
    @State private var addError: String?
    @State private var searchTask: Task<Void, Never>?
    let onAddRequirement: (RequirementSearchItem) -> Bool
    let onUseCustomRequirements: () -> Void

    init(purpose: String, onAddRequirement: @escaping (RequirementSearchItem) -> Bool, onUseCustomRequirements: @escaping () -> Void) {
        _query = State(initialValue: purpose)
        self.onAddRequirement = onAddRequirement
        self.onUseCustomRequirements = onUseCustomRequirements
    }

    private var requirements: [RequirementSearchItem] { viewModel.response?.requirements ?? [] }
    private var selectedRequirements: [RequirementSearchItem] { requirements.filter { selectedRequirementIDs.contains($0.id) } }
    private var requiresPANClarification: Bool { domain == .government && country.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare("India") == .orderedSame && query.localizedCaseInsensitiveContains("PAN") }
    private var canStartSearch: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !country.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (!requiresPANClarification || (!panRoute.isEmpty && !panApplicantCategory.isEmpty)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 13) {
                        Text("Search official sources").font(.system(size: 22, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                        Text("Doculet checks institutional pages and only suggests requirements with clear source evidence.")
                            .font(.system(size: 14)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).fixedSize(horizontal: false, vertical: true)
                        SearchField(text: $query, placeholder: "Purpose to organize")
                        TextField("Country or jurisdiction", text: $country).textFieldStyle(.roundedBorder)
                            .textInputAutocapitalization(.words)
                        Picker("Institution type", selection: $domain) {
                            ForEach(RequirementSearchDomain.allCases) { value in Text(value.title).tag(value) }
                        }
                        .pickerStyle(.menu)
                        if requiresPANClarification {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("PAN application route").font(.system(size: 13, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                                Picker("Application", selection: $panRoute) {
                                    Text("Choose application type").tag("")
                                    Text("New PAN application").tag("new")
                                    Text("Correction to existing PAN").tag("correction")
                                    Text("Reprint without changes").tag("reprint")
                                }.pickerStyle(.menu)
                                Picker("Applicant category", selection: $panApplicantCategory) {
                                    Text("Choose applicant category").tag("")
                                    Text("Individual (Indian citizen)").tag("individual")
                                    Text("Indian entity / organization").tag("indianEntity")
                                    Text("Individual (foreign citizen)").tag("foreignIndividual")
                                    Text("Foreign entity").tag("foreignEntity")
                                }.pickerStyle(.menu)
                                Text("The required form and supporting evidence vary by route and applicant category.")
                                    .font(.system(size: 11)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                            }
                            .padding(12)
                            .background(DoculetTheme.background(scheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        Button(action: search) {
                            if viewModel.isLoading {
                                ProgressView().tint(.white).frame(maxWidth: .infinity)
                            } else {
                                Label("Search requirements", systemImage: "magnifyingglass").frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(viewModel.isLoading || !canStartSearch)
                    }
                    .padding(17).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 21, style: .continuous))

                    if viewModel.isLoading {
                        VStack(spacing: 12) {
                            ProgressView().tint(DoculetTheme.accent(scheme))
                            Text("Searching official pages…").font(.system(size: 14)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 24)
                    }

                    if let response = viewModel.response {
                        sourceCard(response.sources)
                        if !response.uncertainties.isEmpty { uncertaintyCard(response.uncertainties) }
                        VStack(alignment: .leading, spacing: 11) {
                            Text("Requirements found").font(.system(size: 19, weight: .semibold, design: .rounded)).foregroundStyle(DoculetTheme.ink(scheme))
                            ForEach(response.requirements) { requirement in
                                RequirementSearchResultRow(requirement: requirement, isSelected: selectedRequirementIDs.contains(requirement.id)) {
                                    if selectedRequirementIDs.contains(requirement.id) { selectedRequirementIDs.remove(requirement.id) }
                                    else { selectedRequirementIDs.insert(requirement.id) }
                                }
                            }
                        }
                    }

                    if let failure = viewModel.failure {
                        if !failure.sources.isEmpty { sourceCard(failure.sources) }
                        if !failure.conflicts.isEmpty {
                            VStack(alignment: .leading, spacing: 9) {
                                Label("Sources conflict", systemImage: "exclamationmark.triangle.fill")
                                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(.orange)
                                ForEach(failure.conflicts) { conflict in
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(conflict.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                                        Text(conflict.reason).font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                                        ForEach(conflict.sources ?? []) { source in
                                            Link(source.sourceTitle, destination: URL(string: source.sourceURL) ?? URL(string: "https://example.invalid")!)
                                                .font(.system(size: 11)).foregroundStyle(DoculetTheme.accent(scheme))
                                        }
                                    }.padding(.top, 5)
                                }
                            }
                            .padding(16).background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                    }

                    if let message = viewModel.errorMessage {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Couldn’t verify requirements", systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.orange)
                            Text(message).font(.system(size: 13)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).fixedSize(horizontal: false, vertical: true)
                            if !viewModel.isLoading {
                                Button("Retry search", action: retry).font(.system(size: 13, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                            }
                            if viewModel.customCollectionAllowed {
                                Button("Close and add custom requirements", action: useCustomRequirements)
                                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(DoculetTheme.accent(scheme))
                            }
                        }
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    if let addError {
                        Label(addError, systemImage: "exclamationmark.triangle")
                            .font(.system(size: 12)).foregroundStyle(.orange)
                    }
                }
                .padding(18).padding(.bottom, 18)
            }
            .background(DoculetTheme.background(scheme))
            .navigationTitle("Requirement search")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                if viewModel.response != nil {
                    Button("Add selected (\(selectedRequirements.count))") { addSelected() }
                        .buttonStyle(PrimaryButtonStyle()).disabled(selectedRequirements.isEmpty)
                        .padding(.horizontal, 18).padding(.top, 9).padding(.bottom, 8)
                        .background(.regularMaterial)
                }
            }
            .onDisappear { searchTask?.cancel() }
            .animation(.snappy(duration: 0.24), value: selectedRequirementIDs)
            .sensoryFeedback(.selection, trigger: selectedRequirementIDs.count)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(DoculetTheme.background(scheme))
    }

    private func sourceCard(_ sources: [RequirementSearchSource]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Retrieved sources").font(.system(size: 15, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
            ForEach(sources) { source in
                VStack(alignment: .leading, spacing: 3) {
                    if let url = URL(string: source.url) { Link(source.title, destination: url).font(.system(size: 13, weight: .medium)).foregroundStyle(DoculetTheme.accent(scheme)) }
                    Text("\(source.host) · Retrieved \(formattedDate(source.retrievedAt)) · \(source.trustStatus.capitalized) source")
                        .font(.system(size: 10)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                }
            }
        }
        .padding(15).frame(maxWidth: .infinity, alignment: .leading)
        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func uncertaintyCard(_ uncertainties: [RequirementSearchUncertainty]) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("Some pages need review", systemImage: "info.circle")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(.orange)
            ForEach(uncertainties.prefix(5)) { uncertainty in
                Text(uncertainty.reason).font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
            }
        }
        .padding(15).frame(maxWidth: .infinity, alignment: .leading)
        .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func search() {
        searchTask?.cancel()
        selectedRequirementIDs.removeAll()
        let route = requiresPANClarification ? panRoute : nil
        let applicant = requiresPANClarification ? panApplicantCategory : nil
        searchTask = Task { await viewModel.search(query: query, country: country, domain: domain, applicationRoute: route, applicantCategory: applicant) }
    }

    private func retry() {
        searchTask?.cancel()
        searchTask = Task { await viewModel.retry() }
    }

    private func addSelected() {
        addError = nil
        for requirement in selectedRequirements {
            guard requirement.verificationStatus == "verified",
                  !requirement.documentTypes.isEmpty,
                  requirement.documentTypes.count == requirement.acceptedDocumentTypes.count,
                  onAddRequirement(requirement) else {
                addError = "One or more requirements could not be added. Review the source or use a custom requirement instead."
                return
            }
        }
        dismiss()
    }

    private func useCustomRequirements() {
        dismiss()
        onUseCustomRequirements()
    }

    private func formattedDate(_ value: String) -> String {
        guard let date = ISO8601DateFormatter().date(from: value) else { return value }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}

private struct RequirementSearchResultRow: View {
    @Environment(\.colorScheme) private var scheme
    let requirement: RequirementSearchItem
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20)).foregroundStyle(isSelected ? DoculetTheme.accent(scheme) : DoculetTheme.secondaryInk(scheme))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(requirement.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(DoculetTheme.ink(scheme))
                        Spacer()
                        Text(requirement.mandatory ? "REQUIRED" : "OPTIONAL")
                            .font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(0.4).foregroundStyle(DoculetTheme.accent(scheme))
                    }
                    Text(requirement.description).font(.system(size: 12)).foregroundStyle(DoculetTheme.secondaryInk(scheme)).fixedSize(horizontal: false, vertical: true)
                    Text("Accepted: " + requirement.documentTypes.map(\.displayName).joined(separator: ", "))
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(DoculetTheme.secondaryInk(scheme))
                    Text(requirement.sourceTitle).font(.system(size: 11)).foregroundStyle(DoculetTheme.accent(scheme))
                }
            }
            .padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(DoculetTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(DoculetTheme.line.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
