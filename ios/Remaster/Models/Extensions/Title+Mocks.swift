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
}
#endif
