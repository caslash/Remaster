//
//  CopyTests.swift
//  RemasterTests
//
//  The library grid (RMSTR-18) reads a few fields straight off Copy
//  instead of decoding the saved edition for every card. These tests cover how
//  init fills those fields from the edition, the fallbacks when there's no TMDB
//  match, the owned formats being cleaned up, and the full edition still being
//  kept for the detail screen. A copy added by title search (RMSTR-17) is built
//  from a Title instead, with no barcode and no edition, or with the barcode of
//  a lookup that found nothing (RMSTR-48).
//
//  Copy is built here without a container: init only sets properties.
//

import Foundation
import OrderedCollections
import Testing
import Vision
@testable import Remaster

@MainActor
@Suite("Copy")
struct CopyTests {

    // MARK: - Grid fields

    @Test("A matched edition is named by its retail title, with its TMDB poster and year")
    func matchedEditionUsesTMDB() throws {
        let item = try item(from: Fixtures.comboPack)

        // RMSTR-75: a copy is always named by its retail title, so copies of one
        // title can be told apart; the TMDB name is the Title's.
        #expect(item.displayTitle == "Zootopia 2 (4K Ultra HD + Blu-ray) SteelBook")
        #expect(item.posterURL == URL(string: "https://image.tmdb.org/t/p/w500/poster.jpg"))
        #expect(item.year == 2025)
    }

    @Test("An unmatched edition falls back to its UPC title, cover image and year")
    func unmatchedEditionFallsBack() throws {
        let item = try item(from: """
        {
          "id": "0786936900002",
          "upcTitle": "Some Disc (Blu-ray)",
          "year": 1999,
          "coverImageURL": "https://imagestorage.org/0786936900002.jpg",
          "barcodes": { "upc": "786936900002" },
          "packaging": {},
          "editionFlags": {},
          "unmatchedTitle": true
        }
        """)

        #expect(item.displayTitle == "Some Disc (Blu-ray)")
        #expect(item.posterURL == URL(string: "https://imagestorage.org/0786936900002.jpg"))
        #expect(item.year == 1999)
    }

    @Test("A TMDB title with no poster falls back to the cover image")
    func titleWithoutPosterUsesCover() throws {
        let item = try item(from: """
        {
          "id": "0786936900003",
          "upcTitle": "Obscure Film [DVD]",
          "coverImageURL": "https://imagestorage.org/0786936900003.jpg",
          "barcodes": { "upc": "786936900003" },
          "packaging": {},
          "editionFlags": {},
          "title": { "tmdbId": "123", "kind": "movie", "name": "Obscure Film", "year": 1987 },
          "unmatchedTitle": false
        }
        """)

        #expect(item.displayTitle == "Obscure Film [DVD]", "A copy is named by its retail title (RMSTR-75)")
        #expect(item.posterURL == URL(string: "https://imagestorage.org/0786936900003.jpg"))
        #expect(item.year == 1987)
    }

    @Test("An edition with no poster or cover has no poster URL, so the grid shows the placeholder")
    func noImagesMeansNoPosterURL() throws {
        let item = try item(from: Fixtures.minimal)

        #expect(item.posterURL == nil)
        #expect(item.displayTitle == "WandaVision: The Complete Series")
        #expect(item.year == nil)
    }

    @Test("No edition at all leaves the grid fields empty")
    func noEdition() {
        let item = Copy(upc: "786936900004", ean: nil, kind: nil, tmdbId: nil, ownedFormats: nil, edition: nil)

        #expect(item.displayTitle == nil)
        #expect(item.posterURL == nil)
        #expect(item.year == nil)
        #expect(item.getEdition() == nil)
    }

    // MARK: - Owned formats

    @Test("Owned formats are de-duplicated and saved highest first")
    func formatsAreUniqueAndSorted() throws {
        let item = try item(from: Fixtures.comboPack, ownedFormats: ["DVD", "4K UHD", "DVD", "Blu-ray", "4K UHD"])

        #expect(item.ownedFormats == ["4K UHD", "Blu-ray", "DVD"])
    }

    @Test("A format the app doesn't recognise is kept, after the known ones")
    func unknownFormatIsKeptLast() throws {
        let item = try item(from: Fixtures.comboPack, ownedFormats: ["BluRay", "DVD"])

        #expect(item.ownedFormats == ["DVD", "BluRay"])
    }

    @Test("No owned formats stays nil rather than becoming an empty list")
    func nilFormatsStayNil() throws {
        let item = try item(from: Fixtures.comboPack, ownedFormats: nil)

        #expect(item.ownedFormats == nil)
    }

    // MARK: - Edition snapshot

    @Test("The full edition is still kept for the detail screen")
    func editionRoundTrips() throws {
        let item = try item(from: Fixtures.comboPack)

        #expect(item.editionData != nil, "The edition wasn't encoded")
        let edition = try #require(item.getEdition())
        #expect(edition.upcTitle == "Zootopia 2 (4K Ultra HD + Blu-ray) SteelBook")
        #expect(edition.hdr?.count == 2)
        #expect(edition.title?.tmdbId == item.tmdbId)
    }

    // MARK: - Added by title search (RMSTR-17)

    @Test("A copy added by title search takes its grid fields and title key from the Title")
    func titleSearchCopyUsesTitle() {
        let item = Copy(title: hoppers, ownedFormats: [DiscFormat.bluray.rawValue])

        #expect(item.displayTitle == "Hoppers")
        #expect(item.posterURL == URL(string: "https://image.tmdb.org/t/p/w500/hoppers.jpg"))
        #expect(item.year == 2026)
        #expect(item.kind == "movie")
        #expect(item.tmdbId == "1061474")
    }

    @Test("A copy added by title search has no barcode and no edition, so the edition reads as unknown")
    func titleSearchCopyHasNoEdition() {
        let item = Copy(title: hoppers, ownedFormats: [DiscFormat.bluray.rawValue])

        #expect(item.upc == nil)
        #expect(item.ean == nil)
        #expect(item.editionData == nil)
        #expect(item.getEdition() == nil)
    }

    // MARK: - Added by title search after a barcode wasn't found (RMSTR-48)

    /// A barcode the lookup didn't know, and the field it belongs in: a scanned
    /// UPC-E is the UPC; otherwise 13 digits is the EAN and anything shorter
    /// (12-digit UPC-A, 8-digit UPC-E) is the UPC, as in edition-schema.md.
    struct BarcodeCase: CustomTestStringConvertible, Sendable {
        let barcode: String
        let symbology: VNBarcodeSymbology?
        let upc: String?
        let ean: String?

        var testDescription: String { "\(barcode) (\(symbology?.rawValue ?? "typed"))" }
    }

    @Test("A barcode that wasn't found is kept in the field its length or symbology says", arguments: [
        BarcodeCase(barcode: "043396648654", symbology: nil, upc: "043396648654", ean: nil),
        BarcodeCase(barcode: "0043396648654", symbology: nil, upc: nil, ean: "0043396648654"),
        BarcodeCase(barcode: "0043396648654", symbology: .ean13, upc: nil, ean: "0043396648654"),
        BarcodeCase(barcode: "04252614", symbology: nil, upc: "04252614", ean: nil),
        BarcodeCase(barcode: "04252614", symbology: .upce, upc: "04252614", ean: nil),
    ])
    func titleSearchCopyKeepsBarcode(_ barcodeCase: BarcodeCase) {
        let item = Copy(title: hoppers, ownedFormats: [DiscFormat.bluray.rawValue], barcode: barcodeCase.barcode, symbology: barcodeCase.symbology)

        #expect(item.upc == barcodeCase.upc)
        #expect(item.ean == barcodeCase.ean)
    }

    @Test("A copy with a barcode that wasn't found still has no edition, and takes its title from the Title")
    func titleSearchCopyWithBarcodeHasNoEdition() {
        let item = Copy(title: hoppers, ownedFormats: [DiscFormat.bluray.rawValue], barcode: "043396648654")

        #expect(item.editionData == nil)
        #expect(item.getEdition() == nil)
        #expect(item.displayTitle == "Hoppers")
        #expect(item.tmdbId == "1061474")
    }

    @Test("A copy added by title search de-duplicates its formats and keeps them highest first")
    func titleSearchCopySortsFormats() {
        // The picker hands over a Set, so the order is whatever the Set gives.
        let item = Copy(title: hoppers, ownedFormats: ["DVD", "4K UHD", "Blu-ray", "DVD"])

        #expect(item.ownedFormats == ["4K UHD", "Blu-ray", "DVD"])
    }

    @Test("A copy added by title search with no formats stays nil rather than becoming an empty list")
    func titleSearchCopyNoFormats() {
        let item = Copy(title: hoppers, ownedFormats: nil)

        #expect(item.ownedFormats == nil)
    }

    @Test("A TV copy added by title search keeps the seasons picked")
    func titleSearchCopyKeepsSeasons() {
        let wandaVision = TMDBTitle(tmdbId: "85271", kind: .tv, name: "WandaVision")

        #expect(Copy(title: wandaVision, ownedFormats: nil, seasonScope: .specific(seasons: [1, 3])).getSeasonScope() == .specific(seasons: [1, 3]))
        #expect(Copy(title: wandaVision, ownedFormats: nil, seasonScope: .complete).getSeasonScope() == .complete)
    }

    @Test("A copy added without seasons has none, and no old season note")
    func titleSearchCopyWithoutSeasons() {
        let item = Copy(title: TMDBTitle(tmdbId: "85271", kind: .tv, name: "WandaVision"), ownedFormats: nil)

        #expect(item.getSeasonScope() == nil)
        #expect(item.seasonNote == nil)
    }

    @Test("A movie never keeps seasons")
    func titleSearchMovieHasNoSeasons() {
        #expect(Copy(title: hoppers, ownedFormats: nil, seasonScope: .complete).getSeasonScope() == nil)
    }

    @Test("A scanned copy has no season note")
    func scannedCopyHasNoSeasonNote() throws {
        #expect(try item(from: Fixtures.comboPack).seasonNote == nil)
    }

    @Test("A title with no poster or year leaves those grid fields empty")
    func titleSearchCopyWithSparseTitle() {
        let item = Copy(title: TMDBTitle(tmdbId: "85271", kind: .tv, name: "WandaVision"), ownedFormats: nil)

        #expect(item.displayTitle == "WandaVision")
        #expect(item.posterURL == nil)
        #expect(item.year == nil)
        #expect(item.kind == "tv")
    }

    // MARK: - Helpers

    private let hoppers = TMDBTitle(
        tmdbId: "1061474",
        kind: .movie,
        name: "Hoppers",
        year: 2026,
        posterURL: URL(string: "https://image.tmdb.org/t/p/w500/hoppers.jpg")
    )

    private func item(from json: String, ownedFormats: [DiscFormat.RawValue]? = [DiscFormat.uhd.rawValue]) throws -> Copy {
        let edition = try Fixtures.decode(json)
        return Copy(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: edition.title?.kind.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: ownedFormats,
            edition: edition
        )
    }
}
