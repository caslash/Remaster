//
//  MigrateCopies.swift
//  Remaster
//
//  Created by Cameron Slash on 12/6/26.
//

import Foundation

public nonisolated enum MigrateCopies {
    public static func migrate(copies: [RemasterSchemaV2.Copy], legacyPosters: [CopyKey: LegacyPoster]) {
        func legacy(for copy: RemasterSchemaV2.Copy) -> LegacyPoster? {
            legacyPosters[CopyKey(dateAdded: copy.dateAdded, upc: copy.upc, ean: copy.ean, tmdbId: copy.tmdbId)]
        }
        
        let groupedCopies = Dictionary(grouping: copies) { copy in
            TitleGroupKey(kind: copy.kind, tmdbId: copy.tmdbId)
        }
        
        for (group, copies) in groupedCopies {
            if group.tmdbId != nil {
                let newestCopy = copies.first
                let newestCopyTMDBTitle = newestCopy?.getEdition()?.title
                
                let poster = copies.lazy.compactMap(legacy(for:)).first { $0.imageData != nil }
                
                let title: RemasterSchemaV2.Title = .init(
                    displayTitle: newestCopyTMDBTitle?.name ?? newestCopy?.displayTitle ?? "Unknown",
                    year: newestCopyTMDBTitle?.year ?? newestCopy?.year,
                    posterURL: poster?.posterURL ?? newestCopyTMDBTitle?.posterURL ?? newestCopy?.posterURL,
                    kind: group.kind,
                    tmdbId: group.tmdbId,
                    posterUpdatedAt: poster?.posterUpdatedAt,
                    updatedAt: newestCopy?.dateAdded ?? .now,
                    imageData: poster?.imageData
                )
                for copy in copies {
                    copy.title = title
                    if let upcTitle = copy.getEdition()?.upcTitle {
                        copy.displayTitle = upcTitle
                    }
                }
            } else {
                for copy in copies {
                    let edition = copy.getEdition()
                    let poster = legacy(for: copy)
                    
                    copy.title = .init(
                        displayTitle: edition?.upcTitle ?? copy.displayTitle ?? "Unknown",
                        year: copy.year,
                        posterURL: poster?.posterURL ?? copy.posterURL,
                        kind: copy.kind,
                        tmdbId: nil,
                        posterUpdatedAt: poster?.posterUpdatedAt,
                        updatedAt: copy.dateAdded,
                        imageData: poster?.imageData
                    )
                    if let upcTitle = edition?.upcTitle {
                        copy.displayTitle = upcTitle
                    }
                }
            }
        }
    }
}

public nonisolated struct CopyKey: Hashable, Sendable {
    let dateAdded: Date
    let upc: String?
    let ean: String?
    let tmdbId: String?
}

public nonisolated struct LegacyPoster: Sendable {
    let imageData: Data?
    let posterURL: URL?
    let posterUpdatedAt: Date?
}

private nonisolated struct TitleGroupKey: Hashable {
    let kind: Kind.RawValue?
    let tmdbId: String?
}
