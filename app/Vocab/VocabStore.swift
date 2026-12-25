import CoreData
import Foundation
import SwiftData

enum VocabStore {
    static let schema = Schema(versionedSchema: SchemaV2.self)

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
        do {
            return try ModelContainer(for: schema, migrationPlan: VocabMigrationPlan.self, configurations: config)
        } catch {
            guard isUnversioned(at: url) else { throw error }
            try upgradeUnversioned(at: url)
            return try ModelContainer(for: schema, migrationPlan: VocabMigrationPlan.self, configurations: config)
        }
    }

    static func isUnversioned(at url: URL) -> Bool {
        guard let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url) else { return false }
        return !VocabMigrationPlan.schemas.contains { version in
            NSManagedObjectModel.makeManagedObjectModel(for: version.models)?
                .isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata) == true
        }
    }

    private static func upgradeUnversioned(at url: URL) throws {
        let v1 = Schema(versionedSchema: SchemaV1.self)
        let config = ModelConfiguration(schema: v1, url: url, cloudKitDatabase: .none)
        let container = try ModelContainer(for: v1, migrationPlan: UnversionedPlan.self, configurations: config)
        try ModelContext(container).save()
    }

    private enum UnversionedPlan: SchemaMigrationPlan {
        static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
        static var stages: [MigrationStage] { [] }
    }

    static func inMemory() throws -> ModelContainer {
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: VocabMigrationPlan.self, configurations: config)
    }
}
