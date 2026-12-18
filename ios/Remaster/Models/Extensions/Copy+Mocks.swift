//
//  Copy+Mocks.swift
//  Remaster
//
//  Created by Cameron Slash on 12/8/26.
//

#if DEBUG || PROFILING
import Foundation

nonisolated extension Copy {
    static let hoppers = Copy(mock: .hoppers)
    static let grinch = Copy(mock: .grinch)
    static let wandaVision = Copy(mock: .wandaVision)
    /// The box set comes back unmatched, so this is the copy after the user matched it to Shrek.
    static let shrekBoxSet = Copy(mock: .shrekBoxSet, matchedTo: Edition.shrek.title)
    static let shrek = Copy(mock: .shrek)
    static let rickAndMorty = Copy(mock: .rickAndMorty)
    static let rickAndMortySeason7 = Copy(mock: .rickAndMortySeason7)
    static let theOffice = Copy(mock: .theOffice)
    static let arcane = Copy(mock: .arcane)

    /// Builds a copy that owns every disc in the edition, the same way a scanned copy is saved.
    /// - Parameter matchedTitle: The title the user picked for an edition that came back unmatched.
    private convenience init(mock edition: Edition, matchedTo matchedTitle: TMDBTitle? = nil) {
        var edition = edition
        if let matchedTitle {
            edition.title = matchedTitle
        }

        let ownedFormats = edition.discContents?.map(\.format) ?? [edition.format].compactMap { $0 }

        self.init(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: (edition.title?.kind ?? edition.kind)?.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: ownedFormats.map(\.rawValue),
            edition: edition
        )

        try? setSeasonScope(SeasonScope(upcTitle: edition.upcTitle))
    }
}
#endif
