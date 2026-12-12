// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DoculetIntelligence",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "DocumentIntelligence", targets: ["DocumentIntelligence"])
    ],
    targets: [
        .target(
            name: "DocumentIntelligence",
            path: "Doculet",
            exclude: [
                "AGENTS.md",
                "ContentView.swift",
                "CollectionDetailView.swift",
                "CollectionExportViewModel.swift",
                "CollectionExportSheet.swift",
                "DocumentVaultViewModel.swift",
                "DesignSystem.swift",
                "DoculetApp.swift",
                "DocumentDetailView.swift",
                "DocumentImportFlow.swift",
                "DocumentImportService.swift",
                "DocumentImportViewModel.swift",
                "DocumentTaxonomyService.swift",
                "DocumentPreviewSheet.swift",
                "DocumentIntelligenceService.swift",
                "DocumentScannerView.swift",
                "FileStorageService.swift",
                "Models.swift",
                "OnboardingView.swift",
                "ViewModels.swift"
            ],
            sources: ["DocumentIntelligenceEngine.swift", "CollectionMatcher.swift", "CollectionExportService.swift", "DocumentPreviewFileResolver.swift", "RequirementTemplateService.swift"],
            resources: [.copy("Resources/RequirementTemplates.json")]
        ),
        .testTarget(
            name: "DocumentIntelligenceTests",
            dependencies: ["DocumentIntelligence"],
            path: "Tests/DocumentIntelligenceTests"
        )
    ]
)
