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
    static let shrekBoxSet = Copy(mock: .shrekBoxSet)
    static let shrek = Copy(mock: .shrek)
    static let rickAndMorty = Copy(mock: .rickAndMorty)
    static let theOffice = Copy(mock: .theOffice)

    /// Builds a copy that owns every disc in the edition, the same way a scanned copy is saved.
    private convenience init(mock edition: Edition) {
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
