//
//  LibrarySeederTests.swift
//  RemasterTests
//
//  The SEED_LIBRARY data used to check RMSTR-18 AC 2 (a 500-item library loads
//  in under 1 s and scrolls smoothly). These keep the seeded library realistic,
//  so profiling measures what a real library costs. Since RMSTR-75 the grid
//  lists titles, and posters are stored on the title, so the card checks below
//  are made on titles:
//  - every seeded poster is stored like a downloaded one, so the backfill has
//    nothing to fetch while profiling and cards take the stored-poster path;
//  - the stored posters are real JPEGs at the size PosterService stores;
//  - some cards have no cover, so the title placeholder is exercised;
//  - every card has a format badge, as a copy saved through Confirm does;
//  - titles vary, so cells don't all lay out the same text.
//

import Foundation
import ImageIO
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("LibrarySeeder")
struct LibrarySeederTests {
    private let container: ModelContainer
    private let copies: [Copy]
    /// One per Library card.
    private let titles: [Title]

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: Copy.self, Title.self, configurations: configuration)
        LibrarySeeder.seed(container)
        let context = ModelContext(container)
        copies = try context.fetch(FetchDescriptor<Copy>())
        titles = try context.fetch(FetchDescriptor<Title>())
    }

    @Test("Seeding saves 500 copies")
    func seeds500Copies() {
        #expect(copies.count == 500)
    }

    @Test("Seeding fills the grid with 500 cards")
    func seeds500Cards() {
        #expect(titles.count == 500, "The seeded library has \(titles.count) cards, so the grid isn't stress-tested at 500")
    }

    @Test("Every seeded copy belongs to a title")
    func everyCopyHasATitle() {
        #expect(copies.allSatisfy { $0.title != nil })
    }

    @Test("Seeding twice doesn't add a second 500")
    func seedingIsIdempotent() throws {
        LibrarySeeder.seed(container)

        #expect(try ModelContext(container).fetchCount(FetchDescriptor<Copy>()) == 500)
    }

    @Test("The backfill finds nothing to download in a seeded library")
    func backfillHasNothingToDo() throws {
        // The same query PosterService.backfillPosters uses.
        let missing = FetchDescriptor<Title>(predicate: #Predicate { $0.posterURL != nil && $0.imageData == nil })

        #expect(try ModelContext(container).fetchCount(missing) == 0)
    }

    @Test("Every stored poster has the marker the card reloads on")
    func storedPostersHaveMarker() {
        let withPoster = titles.filter { $0.imageData != nil }

        #expect(withPoster.allSatisfy { $0.posterUpdatedAt != nil })
    }

    @Test("Stored posters are 333 × 500 JPEGs of a realistic size, not trivially small")
    func postersAreRealistic() throws {
        let posters = Set(titles.compactMap(\.imageData))
        try #require(!posters.isEmpty, "No seeded title has a stored poster")

        for data in posters {
            let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
            #expect(CGImageSourceGetType(source) as String? == "public.jpeg")
            let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
            #expect(properties[kCGImagePropertyPixelWidth] as? Int == 333)
            #expect(properties[kCGImagePropertyPixelHeight] as? Int == 500)
            // A real downsampled poster is a few tens of KB; a flat fill would
            // be a few KB and decode unrealistically fast.
            #expect(data.count > 10_000, "A seeded poster is only \(data.count) bytes")
        }
    }

    @Test("Posters vary across the library")
    func postersVary() {
        #expect(Set(titles.compactMap(\.imageData)).count >= 8)
    }

    @Test("About one in ten cards has no cover, so the placeholder shows")
    func someCardsHaveNoCover() {
        let coverless = titles.filter { $0.imageData == nil && $0.posterURL == nil }

        #expect((25...100).contains(coverless.count), "\(coverless.count) of \(titles.count) seeded cards have no cover")
    }

    @Test("Every copy has a format, so every card has a badge, as a copy saved through Confirm does")
    func everyCopyHasAFormat() {
        let noFormat = copies.filter { ($0.ownedFormats ?? []).isEmpty }

        #expect(noFormat.isEmpty, "\(noFormat.count) seeded copies have no format: \(Set(noFormat.compactMap(\.displayTitle)))")
    }

    @Test("Titles vary, so cells don't all lay out the same text")
    func titlesVary() {
        #expect(Set(titles.map(\.displayTitle)).count >= 10)
    }

    @Test("Every card has a title")
    func everyCardHasATitle() {
        #expect(titles.allSatisfy { !$0.displayTitle.isEmpty })
    }
}
