import SwiftData
import SwiftUI

@main
struct DoculetApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [StoredDocument.self, StoredDocumentType.self, DocumentCollection.self, CollectionRequirement.self, RequirementSource.self, CollectionDocumentMatch.self])
    }
}
