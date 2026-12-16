//
//  Title+Mocks.swift
//  Remaster
//
//  Created by Cameron Slash on 12/7/26.
//

#if DEBUG || PROFILING
import Foundation

nonisolated extension Title {
    static let shrek = Title(
        displayTitle: "Shrek",
        year: 2001,
        kind: Kind.movie.rawValue,
        tmdbId: "808",
        copies: [Edition.shrek, Edition.shrekBoxSet].map { edition in
            return Copy(
                upc: edition.barcodes.upc,
                ean: edition.barcodes.ean,
                kind: Kind.movie.rawValue,
                tmdbId: edition.title?.tmdbId,
                ownedFormats: edition.discContents?.map { $0.format.rawValue },
                edition: edition
            )
        }
    )

    static let rickAndMorty = Title(
        displayTitle: "Rick and Morty",
        year: 2013,
        posterURL: URL(string: "https://image.tmdb.org/t/p/w500/owhkU6KRqdXoUQpjV8uyZGPtX58.jpg"),
        kind: Kind.tv.rawValue,
        tmdbId: "60625",
        copies: [Edition.rickAndMorty].map { edition in
            return Copy(
                upc: edition.barcodes.upc,
                ean: edition.barcodes.ean,
                kind: Kind.tv.rawValue,
                tmdbId: edition.title?.tmdbId,
                ownedFormats: (edition.discContents?.map(\.format) ?? [edition.format].compactMap { $0 }).map(\.rawValue),
                edition: edition
            )
        }
    )

    static let theOffice = Title(
        displayTitle: "The Office",
        year: 2005,
        posterURL: URL(string: "https://image.tmdb.org/t/p/w500/dg9e5fPRRId8PoBE0F6jl5y85Eu.jpg"),
        kind: Kind.tv.rawValue,
        tmdbId: "2316",
        copies: [Copy.theOffice]
    )
}
#endif
