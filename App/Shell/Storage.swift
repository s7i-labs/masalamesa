import Foundation
import SwiftData

/// The database as it is now. After a release, read "When saved data changes" in docs/testing.md first.
nonisolated enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] {
        AllFeatures.list.flatMap { $0.saved.map(\.model) }
    }
}

nonisolated enum UpgradePlan: SchemaMigrationPlan {
    static let schemas: [any VersionedSchema.Type] = [SchemaV1.self]
    static let stages: [MigrationStage] = []
}

enum Storage {
    /// Saved only on this phone. The store has a fixed place, or SwiftData would move it if the app ever got an App
    /// Group. It's never in iCloud, even if the app gets an iCloud entitlement.
    static func open(
        _ file: URL?, _ models: any VersionedSchema.Type = SchemaV1.self,
        plan: (any SchemaMigrationPlan.Type)? = UpgradePlan.self
    ) throws -> ModelContainer {
        let schema = Schema(versionedSchema: models)
        let place: ModelConfiguration
        if let file {
            try StoreFiles.makeFolder(for: file)
            place = ModelConfiguration(schema: schema, url: file, cloudKitDatabase: .none)
        } else {
            place = ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, groupContainer: .none, cloudKitDatabase: .none
            )
        }
        return try ModelContainer(for: schema, migrationPlan: plan, configurations: place)
    }
}
