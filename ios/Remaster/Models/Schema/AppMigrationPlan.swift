//
//  AppMigrationPlan.swift
//  Remaster
//
//  Created by Cameron Slash on 12/6/26.
//

import Foundation
import SwiftData

public enum AppMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [RemasterSchemaV1.self, RemasterSchemaV2.self]
    }
    
    public static var stages: [MigrationStage] {
        [migrateV1toV2]
    }
    
    static let migrateV1toV2 = MigrationStage.custom(
        fromVersion: RemasterSchemaV1.self,
        toVersion: RemasterSchemaV2.self,
        willMigrate: nil,
        didMigrate: { context in
            var copies = try context.fetch(
                FetchDescriptor<RemasterSchemaV2.Copy>(
                    sortBy: [
                        SortDescriptor(\.dateAdded, order: .reverse)
                    ]
                )
            )
            
            MigrateCopies.migrate(copies: &copies)
            
            try context.save()
        }
    )
}
