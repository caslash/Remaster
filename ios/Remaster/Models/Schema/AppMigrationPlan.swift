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
        [RemasterSchemaV1.self]
    }
    
    public static var stages: [MigrationStage] {
        []
    }
}
