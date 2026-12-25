import Foundation
import SwiftData

enum VocabStore {
    static let schema = Schema(versionedSchema: SchemaV1.self)

    static let container: ModelContainer = {
        let args = ProcessInfo.processInfo.arguments
        #if DEBUG
        if args.contains("-uiTestStore") || args.contains("-firstStart") {
            do { return try inMemory() } catch { fatalError("In-memory store failed: \(error)") }
        }
        if args.contains("-seedShowcase") {
            let url = URL.applicationSupportDirectory.appending(path: "showcase.store")
            do { return try open(at: url) } catch { fatalError("Showcase store failed: \(error)") }
        }
        if !args.filter(["-seedDemo", "-seedStress", "-seedMany", "-forgetDetails"].contains).isEmpty {
            let url = URL.applicationSupportDirectory.appending(path: "debug.store")
            do { return try open(at: url) } catch { fatalError("Debug store failed: \(error)") }
        }
        #endif
        do {
            return try open(at: ModelConfiguration(cloudKitDatabase: .none).url)
        } catch {
            fatalError("Couldn't open the word store: \(error)")
        }
    }()

    static func open(at url: URL) throws -> ModelContainer {
        let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: VocabMigrationPlan.self, configurations: config)
    }

    static func inMemory() throws -> ModelContainer {
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: VocabMigrationPlan.self, configurations: config)
    }
}
