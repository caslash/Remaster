//
//  AppMigrationPlan.swift
//  Remaster
//
//  Created by Cameron Slash on 12/6/26.
//

import Foundation
import SwiftData
import Synchronization

public enum AppMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [RemasterSchemaV1.self, RemasterSchemaV2.self, RemasterSchemaV3.self, RemasterSchemaV4.self]
    }
    
    public static var stages: [MigrationStage] {
        [migrateV1toV2, migrateV2toV3, migrateV3toV4]
    }
    
    private static let legacyPosters = Mutex<[CopyKey: LegacyPoster]>([:])
    
    static let migrateV1toV2 = MigrationStage.custom(
        fromVersion: RemasterSchemaV1.self,
        toVersion: RemasterSchemaV2.self,
        willMigrate: { context in
            let copies = try context.fetch(FetchDescriptor<RemasterSchemaV1.Copy>())
            let stash = Dictionary(
                copies.map { copy in
                    (
                        CopyKey(dateAdded: copy.dateAdded, upc: copy.upc, ean: copy.ean, tmdbId: copy.tmdbId),
                        LegacyPoster(imageData: copy.imageData, posterURL: copy.posterURL, posterUpdatedAt: copy.posterUpdatedAt)
                    )
                },
                uniquingKeysWith: { first, _ in first }
            )
            
            legacyPosters.withLock { $0 = stash }
        },
        didMigrate: { context in
            let copies = try context.fetch(
                FetchDescriptor<RemasterSchemaV2.Copy>(
                    sortBy: [
                        SortDescriptor(\.dateAdded, order: .reverse)
                    ]
                )
            )
            
            let stash = legacyPosters.withLock { stash in
                let taken = stash
                stash = [:]
                return taken
            }
            
            MigrateCopies.migrate(copies: copies, legacyPosters: stash)
            
            try context.save()
        }
    )
    
    static let migrateV2toV3 = MigrationStage.lightweight(fromVersion: RemasterSchemaV2.self, toVersion: RemasterSchemaV3.self)
    
    static let migrateV3toV4 = MigrationStage.custom(
        fromVersion: RemasterSchemaV3.self,
        toVersion: RemasterSchemaV4.self,
        willMigrate: { _ in },
        didMigrate: { context in
            let copies = try context.fetch(
                FetchDescriptor<RemasterSchemaV4.Copy>(
                    predicate: #Predicate { $0.seasonNote == "Complete Series" },
                    sortBy: []
                )
            )
            
            for copy in copies {
                try copy.setSeasonScope(SeasonScope.complete)
            }
            
            try context.save()
        }
    )
}
