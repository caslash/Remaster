//
//  LibrarySeeder.swift
//  Remaster
//
//  Created by Cameron Slash on 11/24/26.
//

#if DEBUG || PROFILING
import FactoryKit
import Foundation
import SwiftData
import UIKit

nonisolated enum LibrarySeeder {
    static func seed(_ container: ModelContainer, count: Int = 500) {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        
        let existing = (try? context.fetchCount(FetchDescriptor<Copy>())) ?? 0
        guard existing == 0 else { return }
        
        var rng = SeededGenerator(seed: 42)
        let editions = [Edition.wandaVision, Edition.grinch, Edition.hoppers]
        let posters: [Data] = (0..<12).map { _ in ArtworkGenerator().makeImageData(using: &rng) }
        let missingImageRate = 0.1
        let unmatchedRate = 0.05
        
        for index in 0..<count {
            var edition = editions.randomElement(using: &rng)!
            let name = name(for: index)
            let addedAt = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970 - Double.random(in: 0...(86_400 * 365 * 5), using: &rng))
            let poster: Data? = Double.random(in: 0..<1, using: &rng) >= missingImageRate ? posters.randomElement(using: &rng)! : nil
            let isMatched = Double.random(in: 0..<1, using: &rng) >= unmatchedRate
            let kind = edition.title?.kind ?? .movie
            let year = edition.title?.year ?? edition.year
            
            edition.upcTitle = name
            edition.title = isMatched ? TMDBTitle(
                tmdbId: "seed-\(index)",
                kind: kind,
                name: name,
                year: year,
                imdbId: nil,
                posterURL: poster == nil ? nil : edition.title?.posterURL
            ) : nil
            
            if poster == nil {
                edition.coverImageURL = nil
            }
            
            let fallbackOwnedFormats = edition.format.map { [$0.rawValue] } ?? []
            
            let copy = Copy(
                upc: edition.barcodes.upc,
                ean: edition.barcodes.ean,
                kind: edition.title?.kind.rawValue,
                tmdbId: edition.title?.tmdbId,
                ownedFormats: edition.discContents?.map { $0.format.rawValue } ?? fallbackOwnedFormats,
                edition: edition,
                dateAdded: addedAt
            )
            
            let title = Title(
                displayTitle: name,
                year: year,
                posterURL: poster == nil ? nil : copy.posterURL,
                kind: copy.kind,
                tmdbId: copy.tmdbId,
                posterUpdatedAt: poster == nil ? nil : addedAt,
                updatedAt: addedAt,
                imageData: poster
            )
            
            context.insert(title)
            context.insert(copy)
            copy.title = title
        }
        
        do {
            try context.save()
        } catch {
            assertionFailure("Library seeding failed: \(error)")
        }
    }
    
    private static func name(for index: Int) -> String {
        let base = names[index % names.count]
        let round = index / names.count
        return round == 0 ? base : "\(base) \(round + 1)"
    }
    
    private static let names = [
        "Alien", "Heat", "Arrival", "Dune", "Jaws", "Se7en", "Up", "Tenet",
        "Hoppers", "WandaVision", "How the Grinch Stole Christmas", "Barnyard",
        "Loki", "Shrek", "The Dark Knight", "Inception", "Zodiac", "Her",
        "Moon", "Drive", "Coco", "Brave", "Fargo", "Twin Peaks",
        "Mad Max: Fury Road", "Blade Runner 2049", "The Grand Budapest Hotel",
        "Everything Everywhere All at Once", "Spider-Man: Across the Spider-Verse",
        "The Lord of the Rings: The Return of the King", "Parasite", "Ran",
        "Akira", "Paprika", "Gravity", "Interstellar", "Sicario", "Prisoners",
        "Severance", "The Bear",
    ]
}

nonisolated struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    
    init(seed: UInt64) { self.state = seed }
    
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
#endif
