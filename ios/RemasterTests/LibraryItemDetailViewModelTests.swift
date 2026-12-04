//
//  LibraryItemDetailViewModelTests.swift
//  RemasterTests
//
//  The library item detail screen (RMSTR-18 AC 5 and 6): the saved edition it
//  shows, the copy count, and Delete. The Edition row's wording is
//  Edition.editionText, tested in EditionTextTests. Also the poster's format
//  badge and whether a copy was added by title search (RMSTR-17), which shows
//  "Unknown" for the edition with a footer explaining why. And matching an
//  unmatched copy to a title from this screen (RMSTR-74).
//
//  The view model resolves LibraryManaging and PosterStore from Container.shared
//  when it's created, so each test registers a real LibraryService on a fresh
//  in-memory container, and a stand-in poster store, first.
//  Each test gets its own Container.shared (FactoryTesting's .container trait),
//  so suites that register stand-ins can run in parallel without swapping each
//  other's registrations.
//

import FactoryKit
import FactoryTesting
import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("LibraryItemDetailViewModel", .container)
final class LibraryItemDetailViewModelTests {
    private let container: ModelContainer

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: LibraryItem.self, configurations: configuration)
        self.container = container

        let posters = RecordingPosterStore()
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        // Registered explicitly: the test host app has already created a
        // LibraryService singleton on its real store, and .container copies the
        // singleton cache into each test.
        Container.shared.libraryService.register { LibraryService() }
    }

    // MARK: - Edition (AC 5: edition info if known)

    @Test("The saved edition snapshot is what the screen shows")
    func showsSavedEdition() throws {
        let item = try item(upc: "786936900001", ean: nil, packaging: #"{ "steelbook": true }"#)

        let viewModel = makeViewModel(for: item)

        #expect(viewModel.edition?.upcTitle == "Test edition")
        #expect(viewModel.edition?.editionText == "Steelbook")
    }

    @Test("A copy saved without an edition has no edition to show")
    func noEdition() {
        let item = LibraryItem(upc: "786936900001", ean: nil, kind: nil, tmdbId: nil, ownedFormats: nil, edition: nil)

        let viewModel = makeViewModel(for: item)

        #expect(viewModel.edition == nil)
    }

    // MARK: - Added by title search (RMSTR-17)

    @Test("A copy added by title search is marked as such, with no edition")
    func titleSearchCopy() {
        let item = LibraryItem(title: Title(tmdbId: "1061474", kind: .movie, name: "Hoppers"), ownedFormats: [DiscFormat.bluray.rawValue])

        let viewModel = makeViewModel(for: item)

        #expect(viewModel.wasAddedByTitleSearch)
        #expect(viewModel.edition == nil)
    }

    @Test("A scanned copy wasn't added by title search")
    func scannedCopy() throws {
        let viewModel = makeViewModel(for: try item(upc: "786936900001", ean: nil))

        #expect(!viewModel.wasAddedByTitleSearch)
    }

    @Test("A scanned copy with only an EAN wasn't added by title search")
    func scannedEANOnlyCopy() throws {
        let viewModel = makeViewModel(for: try item(upc: nil, ean: "5051892230476"))

        #expect(!viewModel.wasAddedByTitleSearch)
    }

    @Test("A scanned copy whose saved edition can't be decoded isn't mistaken for a title search add")
    func undecodableEditionIsNotTitleSearch() throws {
        let item = try item(upc: "786936900001", ean: nil)
        // As if Edition changed in a way this older saved copy doesn't match.
        item.editionData = Data(#"{ "not": "an edition" }"#.utf8)

        let viewModel = makeViewModel(for: item)

        #expect(viewModel.edition == nil, "The test needs an edition that fails to decode")
        #expect(!viewModel.wasAddedByTitleSearch, "A copy with a barcode would claim to have none")
    }

    // MARK: - A barcode that wasn't found, added by title search (RMSTR-48)

    // RMSTR-48 changed the rule this used to test: a copy with a barcode but no
    // saved edition now reads as edition unknown, because that's what a copy
    // added by title search after a failed lookup looks like.
    @Test("A copy with a barcode but no saved edition reads as edition unknown")
    func barcodeWithoutEditionIsEditionUnknown() {
        let item = LibraryItem(upc: "786936900001", ean: nil, kind: nil, tmdbId: nil, ownedFormats: nil, edition: nil)

        #expect(makeViewModel(for: item).wasAddedByTitleSearch)
    }

    @Test("A copy added by title search after a failed lookup keeps its barcode for the footer")
    func titleSearchCopyWithBarcode() {
        let item = LibraryItem(title: Title(tmdbId: "1061474", kind: .movie, name: "Hoppers"), ownedFormats: [DiscFormat.bluray.rawValue], barcode: "043396648654")

        let viewModel = makeViewModel(for: item)

        #expect(viewModel.wasAddedByTitleSearch)
        #expect(viewModel.barcode == "043396648654")
        #expect(viewModel.edition == nil)
    }

    @Test("The barcode falls back to the EAN when there's no UPC")
    func barcodeFallsBackToEAN() {
        let item = LibraryItem(title: Title(tmdbId: "1061474", kind: .movie, name: "Hoppers"), ownedFormats: nil, barcode: "0043396648654")

        #expect(makeViewModel(for: item).barcode == "0043396648654")
    }

    @Test("A copy added by title search with no barcode has none to show")
    func titleSearchCopyWithoutBarcode() {
        let item = LibraryItem(title: Title(tmdbId: "1061474", kind: .movie, name: "Hoppers"), ownedFormats: nil)

        #expect(makeViewModel(for: item).barcode == nil)
    }

    @Test("A copy saved with the old placeholder edition still reads as having an edition")
    func placeholderEditionIsNotTitleSearch() throws {
        // Title search adds made before RMSTR-17 dropped the placeholder: no
        // barcode, but editionData is set. Re-add these to get the Unknown row.
        let item = try item(upc: nil, ean: nil)

        let viewModel = makeViewModel(for: item)

        #expect(viewModel.edition != nil)
        #expect(!viewModel.wasAddedByTitleSearch)
    }

    // MARK: - Format badge

    @Test("The badge shows the highest format owned, not the one the lookup reported")
    func badgeShowsHighestOwnedFormat() throws {
        // The edition says 4K UHD; this copy is only the Blu-ray and DVD.
        let item = try item(upc: "043396648654", ean: nil)
        item.ownedFormats = [DiscFormat.dvd.rawValue, DiscFormat.bluray.rawValue]

        #expect(makeViewModel(for: item).highestFormat == .bluray)
    }

    @Test("The badge sorts formats saved out of order before picking the highest")
    func badgeSortsSavedFormats() throws {
        let item = try item(upc: "043396648654", ean: nil)
        // Assigned after init, so they stay in this order, as older copies can.
        item.ownedFormats = [DiscFormat.dvd.rawValue, DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]

        #expect(makeViewModel(for: item).highestFormat == .uhd)
    }

    @Test("A saved format the app doesn't recognise never takes the badge")
    func badgeSkipsUnknownFormat() throws {
        let item = try item(upc: "043396648654", ean: nil)
        item.ownedFormats = ["BluRay", DiscFormat.dvd.rawValue]

        #expect(makeViewModel(for: item).highestFormat == .dvd)
    }

    @Test("A copy whose only format isn't recognised shows no badge")
    func badgeWithOnlyUnknownFormat() throws {
        let item = try item(upc: "043396648654", ean: nil)
        item.ownedFormats = ["BluRay"]

        #expect(makeViewModel(for: item).highestFormat == nil)
    }

    @Test("A copy with no formats falls back to the edition's format", arguments: [nil, [String]()])
    func badgeFallsBackToEdition(_ ownedFormats: [String]?) throws {
        let item = try item(upc: "043396648654", ean: nil)
        item.ownedFormats = ownedFormats

        #expect(makeViewModel(for: item).highestFormat == .uhd)
    }

    @Test("A copy added by title search badges its highest picked format")
    func badgeForTitleSearchCopy() {
        let item = LibraryItem(title: Title(tmdbId: "1061474", kind: .movie, name: "Hoppers"), ownedFormats: ["DVD", "Blu-ray"])

        #expect(makeViewModel(for: item).highestFormat == .bluray)
    }

    @Test("A copy with no formats and no edition shows no badge")
    func noBadgeWithoutFormatsOrEdition() {
        let item = LibraryItem(title: Title(tmdbId: "1061474", kind: .movie, name: "Hoppers"), ownedFormats: nil)

        #expect(makeViewModel(for: item).highestFormat == nil)
    }

    // MARK: - Copies

    @Test("One copy saved with both a UPC and an EAN counts as one copy")
    func oneCopyWithBothBarcodes() throws {
        // Every sample edition the app ships with has both barcodes.
        let item = try item(upc: "043396648654", ean: "0043396648654")
        try seed(item)

        let viewModel = makeViewModel(for: item)
        viewModel.refreshCopies()

        #expect(viewModel.copies == 1, "A single copy was counted \(viewModel.copies) times")
    }

    @Test("Two copies of the same disc count as two")
    func twoCopiesOfTheSameDisc() throws {
        let first = try item(upc: "043396648654", ean: "0043396648654")
        try seed(first)
        try seed(item(upc: "043396648654", ean: "0043396648654"))

        let viewModel = makeViewModel(for: first)
        viewModel.refreshCopies()

        #expect(viewModel.copies == 2)
    }

    @Test("A copy with only an EAN counts as one")
    func eanOnlyCopy() throws {
        let item = try item(upc: nil, ean: "5051892230476")
        try seed(item)

        let viewModel = makeViewModel(for: item)
        viewModel.refreshCopies()

        #expect(viewModel.copies == 1)
    }

    @Test("Copies of other discs aren't counted")
    func otherDiscsAreNotCounted() throws {
        let item = try item(upc: "043396648654", ean: nil)
        try seed(item)
        try seed(self.item(upc: "786936900001", ean: nil))

        let viewModel = makeViewModel(for: item)
        viewModel.refreshCopies()

        #expect(viewModel.copies == 1)
    }

    // MARK: - Delete (AC 6)

    @Test("Delete removes the copy from the store and then finishes")
    func deleteRemovesAndCompletes() throws {
        let item = try item(upc: "043396648654", ean: nil)
        try seed(item)
        let viewModel = makeViewModel(for: item)
        var completions = 0

        viewModel.deleteItem { completions += 1 }

        #expect(completions == 1)
        #expect(viewModel.error == nil)
        #expect(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).isEmpty, "The copy is still in the store")
    }

    @Test("Delete leaves the user's other copies alone")
    func deleteLeavesOtherItems() throws {
        let remove = try item(upc: "043396648654", ean: nil)
        let keep = try item(upc: "786936900001", ean: nil)
        try seed(remove)
        try seed(keep)
        let viewModel = makeViewModel(for: remove)

        viewModel.deleteItem { }

        let saved = try ModelContext(container).fetch(FetchDescriptor<LibraryItem>())
        #expect(saved.map(\.upc) == ["786936900001"])
    }

    // MARK: - Matching an unmatched copy (RMSTR-74)

    @Test("A pick attaches the title, and the screen's edition shows it straight away")
    func pickUpdatesEdition() throws {
        let item = try item(upc: "0191329282809", ean: nil)
        try seed(item)
        let viewModel = makeViewModel(for: item)
        #expect(viewModel.edition?.title == nil, "The test needs an unmatched copy")

        viewModel.updateEditionTitle(Self.grinch)

        #expect(viewModel.error == nil, "The match failed: \(String(describing: viewModel.error))")
        #expect(viewModel.edition?.title?.tmdbId == "8871", "The screen still shows the edition from before the pick")
        #expect(viewModel.edition?.upcTitle == "Test edition", "The pick changed the edition's retail title")
    }

    @Test("A pick updates what the header and the grid show for the copy")
    func pickUpdatesCopy() throws {
        let item = try item(upc: "0191329282809", ean: nil)
        try seed(item)
        let viewModel = makeViewModel(for: item)

        viewModel.updateEditionTitle(Self.grinch)

        #expect(viewModel.libraryItem.displayTitle == "How the Grinch Stole Christmas")
        #expect(viewModel.libraryItem.year == 2000)
        #expect(viewModel.libraryItem.tmdbId == "8871")
        #expect(viewModel.kind == .movie)
    }

    @Test("A pick is saved, not just shown")
    func pickIsSaved() throws {
        let item = try item(upc: "0191329282809", ean: nil)
        try seed(item)
        let viewModel = makeViewModel(for: item)

        viewModel.updateEditionTitle(Self.grinch)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).first)
        #expect(saved.tmdbId == "8871")
        #expect(saved.getEdition()?.title?.name == "How the Grinch Stole Christmas")
    }

    @Test("A pick of a title already owned keeps both copies, with no error")
    func pickOfOwnedTitle() throws {
        let owned = LibraryItem(title: Self.grinch, ownedFormats: [DiscFormat.bluray.rawValue])
        try seed(owned)
        let item = try item(upc: "0191329282809", ean: nil)
        try seed(item)
        let viewModel = makeViewModel(for: item)

        viewModel.updateEditionTitle(Self.grinch)

        #expect(viewModel.error == nil)
        #expect(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).count == 2)
    }

    // MARK: - Helpers

    /// The title the Grinch disc is matched to (RMSTR-74).
    private static let grinch = Title(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas", year: 2000,
                                      posterURL: URL(string: "https://image.tmdb.org/t/p/w500/1WZbbPApEivA421gCOluuzMMKCk.jpg"))

    private func makeViewModel(for item: LibraryItem) -> LibraryItemDetailViewModel {
        LibraryItemDetailViewModel(libraryItem: item)
    }

    private func seed(_ item: LibraryItem) throws {
        container.mainContext.insert(item)
        try container.mainContext.save()
    }

    private func item(upc: String?, ean: String?, packaging: String = "{}", flags: String = "{}") throws -> LibraryItem {
        var barcodes: [String] = []
        if let upc { barcodes.append(#""upc": "\#(upc)""#) }
        if let ean { barcodes.append(#""ean": "\#(ean)""#) }

        let edition = try Fixtures.decode("""
        {
          "id": "\(ean ?? upc ?? "unknown")",
          "upcTitle": "Test edition",
          "barcodes": { \(barcodes.joined(separator: ", ")) },
          "format": "4K UHD",
          "packaging": \(packaging),
          "editionFlags": \(flags),
          "unmatchedTitle": true
        }
        """)

        return LibraryItem(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: nil,
            tmdbId: nil,
            ownedFormats: [DiscFormat.uhd.rawValue],
            edition: edition
        )
    }
}
