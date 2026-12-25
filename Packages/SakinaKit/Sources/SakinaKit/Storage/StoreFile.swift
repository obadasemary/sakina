import CoreData
import Foundation
import SwiftData

@MainActor @Observable
final class StoreFile {
    private(set) var isSaving: Bool
    private(set) var revision = 0

    let container: ModelContainer
    private let isOnDisk: Bool

    init(
        _ version: any VersionedSchema.Type, migrations: (any SchemaMigrationPlan.Type)? = nil,
        url: URL, load: (ModelContext) throws -> Void
    ) {
        let schema = Schema(versionedSchema: version)
        do {
            let container = try Self.container(for: schema, migrations: migrations, at: url)
            try load(ModelContext(container))
            self.container = container
            isOnDisk = true
        } catch {
            container = Self.temporaryContainer(for: schema, named: url.lastPathComponent)
            isOnDisk = false
        }
        isSaving = isOnDisk
    }

    func save(_ write: (ModelContext) throws -> Void, onSaved: () -> Void = {}) {
        do {
            let context = ModelContext(container)
            try write(context)
            try context.save()
            onSaved()
            isSaving = isOnDisk
        } catch {
            isSaving = false
        }
        revision += 1
    }

    func noteUnreadable() {
        revision += 1
    }

    private static func container(
        for schema: Schema, migrations: (any SchemaMigrationPlan.Type)?, at url: URL
    ) throws -> ModelContainer {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard !isFromNewerVersion(url, than: schema.version) else {
            throw CocoaError(.persistentStoreIncompatibleVersionHash)
        }
        return try ModelContainer(
            for: schema, migrationPlan: migrations,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
    }

    private static func isFromNewerVersion(_ url: URL, than version: Schema.Version) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        let versions = metadata?[NSStoreModelVersionIdentifiersKey] as? [String] ?? []
        let current = "\(version.major).\(version.minor).\(version.patch)"
        return versions.contains {
            $0.first?.isNumber == true && $0.compare(current, options: .numeric) == .orderedDescending
        }
    }

    private static func temporaryContainer(for schema: Schema, named name: String) -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            ))
        } catch {
            fatalError("\(name) cannot be kept in memory: \(error)")
        }
    }
}
