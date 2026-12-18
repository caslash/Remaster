//
//  Title+Mocks.swift
//  Remaster
//
//  Created by Cameron Slash on 12/7/26.
//

#if DEBUG || PROFILING
import Foundation

nonisolated extension Title {
    static let hoppers = Title(mock: [Copy.hoppers])
    static let grinch = Title(mock: [Copy.grinch])
    static let wandaVision = Title(mock: [Copy.wandaVision])
    static let shrek = Title(mock: [Copy.shrek, Copy.shrekBoxSet])
    static let rickAndMorty = Title(mock: [Copy.rickAndMortySeason7, Copy.rickAndMorty])
    static let theOffice = Title(mock: [Copy.theOffice])
    /// A show whose only copy has no season scope.
    static let arcane = Title(mock: [Copy.arcane])

    /// Builds a title from its first copy, the same way `LibraryService` does when a copy is added.
    private convenience init(mock copies: [Copy]) {
        let first = copies.first

        self.init(
            displayTitle: first?.getEdition()?.title?.name ?? first?.displayTitle ?? "Unknown",
            year: first?.year,
            posterURL: first?.posterURL,
            kind: first?.kind,
            tmdbId: first?.tmdbId,
            copies: copies
        )
    }
}
#endif
