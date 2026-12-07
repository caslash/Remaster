//
//  MigrateCopies.swift
//  Remaster
//
//  Created by Cameron Slash on 12/6/26.
//

public nonisolated enum MigrateCopies {
    public static func migrate(copies: [RemasterSchemaV2.Copy]) {
        let groupedCopies = Dictionary(grouping: copies) { copy in
            TitleGroupKey(kind: copy.kind, tmdbId: copy.tmdbId)
        }
        
        for (group, copies) in groupedCopies {
            if group.tmdbId != nil {
                let newestCopy = copies.first
                let newestCopyTMDBTitle = newestCopy?.getEdition()?.title
                let title: RemasterSchemaV2.Title = .init(
                    displayTitle: newestCopyTMDBTitle?.name ?? newestCopy?.displayTitle ?? "Unknown",
                    year: newestCopyTMDBTitle?.year ?? newestCopy?.year,
                    posterURL: newestCopyTMDBTitle?.posterURL ?? newestCopy?.posterURL,
                    kind: group.kind,
                    tmdbId: group.tmdbId
                )
                for copy in copies {
                    copy.title = title
                }
            } else {
                for copy in copies {
                    copy.title = .init(
                        displayTitle: copy.displayTitle ?? "Unknown",
                        year: copy.year,
                        posterURL: copy.posterURL,
                        kind: copy.kind,
                        tmdbId: nil
                    )
                }
            }
        }
    }
}

private nonisolated struct TitleGroupKey: Hashable {
    let kind: Kind.RawValue?
    let tmdbId: String?
}
