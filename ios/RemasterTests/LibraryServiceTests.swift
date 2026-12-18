//
//  LibraryServiceTests.swift
//  RemasterTests
//
//  The on-device library store (RMSTR-14): saving a copy, the duplicate rules,
//  and the two lookups they're built on.
//
//  The duplicate rules (RMSTR-17, after RMSTR-75 made several copies of a title
//  normal):
//  - A scan matches by barcode first. Same barcode with nothing new is
//    .duplicate; with new formats it's .extraFormat. Several copies of the disc
//    are compared one at a time: the copy missing the fewest picked formats
//    wins, and the newest wins a tie.
//  - A scan whose barcode isn't owned, of a title that is, is another release:
//    .ownedInOtherFormats with every format owned of that title, whatever was
//    picked.
//  - A title search add has no barcode, so it matches by title: any overlap
//    with the formats owned of that title is .duplicate; none is
//    .ownedInOtherFormats with those formats.
//
//  Matching an unmatched copy to a title (RMSTR-74) sets the copy's title
//  fields and the saved edition's title, keeps the edition's own fields, and
//  leaves a title already owned as a separate copy.
//
//  RMSTR-75: copies are saved under a Title (one per kind + TMDB ID, or one
//  per unmatched disc), which owns the poster and is what the grid lists.
//  Deleting a title's last copy deletes the title; deleting a title deletes its
//  copies; a match moves the copy to the picked title and drops an emptied one.
//
//  The lookup tests seed the store directly; only the saving tests go through
//  addToLibrary.
//
//  LibraryService resolves its ModelContainer and PosterStore from
//  Container.shared when it's created, so each test registers a fresh in-memory
//  container and a stand-in poster store first.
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
@Suite("LibraryService", .container)
final class LibraryServiceTests {
    private let container: ModelContainer
    private let service: LibraryService
    private let posters = RecordingPosterStore()

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Copy.self, configurations: configuration)
        self.container = container

        // A stand-in poster store, so saving never downloads a real poster
        // (and never hits another suite's URLProtocol stub).
        let posters = self.posters
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        service = LibraryService()
    }

    // MARK: - Saving

    @Test("A saved copy is written to the store, not just staged")
    func addSaves() async throws {
        try await service.addToLibrary(item(upc: "786936900001", ean: "0786936900001", title: zootopia))

        // A separate context only sees what the main context actually saved.
        let saved = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(saved.count == 1)
        #expect(saved.first?.upc == "786936900001")
    }

    @Test("A new copy's formats are saved highest first, whatever order they were picked in")
    func addSortsFormats() async throws {
        let combo = try item(upc: "043396648654", ean: nil, title: nil)
        combo.ownedFormats = [DiscFormat.dvd.rawValue, DiscFormat.bluray.rawValue, DiscFormat.uhd.rawValue]

        try await service.addToLibrary(combo)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.ownedFormats == ["4K UHD", "Blu-ray", "DVD"])
    }

    @Test("A saved copy keeps the edition snapshot and the owned formats")
    func addKeepsSnapshot() async throws {
        let edition = try Fixtures.decode(Fixtures.comboPack)
        try await service.addToLibrary(Copy(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: edition.title?.kind.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue],
            edition: edition
        ))

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.ownedFormats == ["4K UHD", "Blu-ray"])
        #expect(saved.getEdition()?.upcTitle == "Zootopia 2 (4K Ultra HD + Blu-ray) SteelBook")
        #expect(saved.getEdition()?.hdr?.count == 2)
    }

    @Test("The fields the library grid shows are saved with the copy (RMSTR-18)")
    func addSavesGridFields() async throws {
        let edition = try Fixtures.decode(Fixtures.comboPack)
        try await service.addToLibrary(Copy(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: edition.title?.kind.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: [DiscFormat.uhd.rawValue],
            edition: edition
        ))

        // Read back from a separate context, so this checks what was stored,
        // not the values still sitting on the inserted object.
        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        // RMSTR-75: the copy keeps its retail title; the card shows its Title's name.
        #expect(saved.displayTitle == "Zootopia 2 (4K Ultra HD + Blu-ray) SteelBook")
        #expect(saved.title?.displayTitle == "Zootopia 2")
        #expect(saved.posterURL == URL(string: "https://image.tmdb.org/t/p/w500/poster.jpg"))
        #expect(saved.year == 2025)
    }

    // MARK: - Posters (RMSTR-18 AC 3)

    @Test("A saved copy with a poster URL has its poster stored")
    func saveRequestsPoster() async throws {
        let edition = try Fixtures.decode(Fixtures.comboPack)
        try await service.addToLibrary(Copy(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: edition.title?.kind.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: [DiscFormat.uhd.rawValue],
            edition: edition
        ))

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        let request = try #require(await posters.waitForSave(), "No poster was requested after saving")
        // RMSTR-75: posters are stored on the title, shared by its copies.
        #expect(request.id == saved.title?.persistentModelID, "The poster was requested for another item, or with a temporary ID")
        #expect(request.url == URL(string: "https://image.tmdb.org/t/p/w500/poster.jpg"))
    }

    @Test("A copy with no poster URL doesn't request a poster")
    func noPosterURLNoRequest() async throws {
        try await service.addToLibrary(item(upc: "043396648654", ean: nil, title: nil))

        #expect(await posters.waitForSave(timeout: .milliseconds(300)) == nil)
    }

    @Test("A poster that fails to download doesn't fail the save")
    func posterFailureDoesNotFailSave() async throws {
        posters.failSaves = true
        let edition = try Fixtures.decode(Fixtures.comboPack)

        // The copy is saved either way; the backfill retries the poster later.
        // Throwing here would tell the collector the save failed when it didn't.
        try await service.addToLibrary(Copy(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: edition.title?.kind.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: [DiscFormat.uhd.rawValue],
            edition: edition
        ))

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 1)
    }

    @Test("Saving doesn't wait for the poster to download")
    func saveDoesNotWaitForPoster() async throws {
        posters.saveDelay = .seconds(2)
        let edition = try Fixtures.decode(Fixtures.comboPack)
        let clock = ContinuousClock()

        // The Added to Library banner has to appear within 1 s of Add.
        let elapsed = try await clock.measure {
            try await service.addToLibrary(Copy(
                upc: edition.barcodes.upc,
                ean: edition.barcodes.ean,
                kind: edition.title?.kind.rawValue,
                tmdbId: edition.title?.tmdbId,
                ownedFormats: [DiscFormat.uhd.rawValue],
                edition: edition
            ))
        }

        #expect(elapsed < .seconds(1), "addToLibrary took \(elapsed), waiting on the poster download")
    }

    // MARK: - Deleting (RMSTR-18 AC 6)

    @Test("Deleting a copy removes it from the store, not just the main context")
    func deleteRemovesFromStore() async throws {
        let keep = try item(upc: "786936900001", ean: nil, title: zootopia)
        let remove = try item(upc: "043396648654", ean: nil, title: nil)
        try seed(keep)
        try seed(remove)

        try service.deleteFromLibrary(remove)

        // A separate context only sees what was actually saved.
        let saved = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(saved.count == 1, "The deleted copy is still in the store")
        #expect(saved.first?.upc == "786936900001", "The wrong copy was deleted")
    }

    @Test("Deleting one of two copies of a disc leaves the other")
    func deleteOneOfTwoCopies() async throws {
        let first = try item(upc: "043396648654", ean: nil, title: nil)
        let second = try item(upc: "043396648654", ean: nil, title: nil)
        try seed(first)
        try seed(second)

        try service.deleteFromLibrary(first)

        let saved = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(saved.map(\.persistentModelID) == [second.persistentModelID])
    }

    @Test("A deleted copy is no longer a duplicate, so the disc can be added again")
    func deletedCopyIsNotADuplicate() async throws {
        let owned = try item(upc: "786936900001", ean: nil, title: zootopia)
        try seed(owned)

        try service.deleteFromLibrary(owned)

        try await service.addToLibrary(item(upc: "786936900001", ean: nil, title: zootopia))
        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 1)
    }

    // MARK: - Counting copies

    @Test("Copies of a disc are counted by UPC, and other discs aren't")
    func countsCopiesByUPC() async throws {
        try seed(item(upc: "043396648654", ean: nil, title: nil))
        try seed(item(upc: "043396648654", ean: nil, title: nil))
        try seed(item(upc: "786936900001", ean: nil, title: nil))

        #expect(try service.findAmountOfCopiesWithBarcode(upc: "043396648654", ean: nil) == 2)
    }

    @Test("Copies of a disc are counted by EAN")
    func countsCopiesByEAN() async throws {
        try seed(item(upc: nil, ean: "5051892230476", title: nil))

        #expect(try service.findAmountOfCopiesWithBarcode(upc: nil, ean: "5051892230476") == 1)
    }

    @Test("A copy saved with both barcodes counts once, not once per barcode")
    func copyWithBothBarcodesCountsOnce() async throws {
        try seed(item(upc: "043396648654", ean: "0043396648654", title: nil))

        #expect(try service.findAmountOfCopiesWithBarcode(upc: "043396648654", ean: "0043396648654") == 1)
    }

    @Test("Two copies saved with both barcodes count as two")
    func twoCopiesWithBothBarcodes() async throws {
        try seed(item(upc: "043396648654", ean: "0043396648654", title: nil))
        try seed(item(upc: "043396648654", ean: "0043396648654", title: nil))

        #expect(try service.findAmountOfCopiesWithBarcode(upc: "043396648654", ean: "0043396648654") == 2)
    }

    @Test("Copies saved with only one of the barcodes still count")
    func copiesWithOneBarcodeCount() async throws {
        try seed(item(upc: "043396648654", ean: nil, title: nil))
        try seed(item(upc: nil, ean: "0043396648654", title: nil))

        #expect(try service.findAmountOfCopiesWithBarcode(upc: "043396648654", ean: "0043396648654") == 2)
    }

    @Test("A missing barcode never matches copies that are missing the same one")
    func missingBarcodeMatchesNothing() async throws {
        // Neither copy has a UPC, and the query has no EAN: nil must not equal nil.
        try seed(item(upc: nil, ean: "5051892230476", title: nil))
        try seed(item(upc: nil, ean: "0191329282809", title: nil))

        #expect(try service.findAmountOfCopiesWithBarcode(upc: "043396648654", ean: nil) == 0)
    }

    @Test("No barcode at all counts no copies")
    func noBarcodeCountsNothing() async throws {
        try seed(item(upc: nil, ean: "5051892230476", title: nil))

        #expect(try service.findAmountOfCopiesWithBarcode(upc: nil, ean: nil) == 0)
    }

    // MARK: - Duplicate rules (RMSTR-14)

    @Test("The same disc again is Already in your library, matched by UPC")
    func sameUPCIsDuplicate() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.item(upc: "786936900001", ean: nil, title: self.zootopia))
        }
    }

    @Test("The same disc again is Already in your library, matched by EAN")
    func sameEANIsDuplicate() async throws {
        try seed(item(upc: nil, ean: "5051892230476", title: nil))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.item(upc: nil, ean: "5051892230476", title: nil))
        }
    }

    @Test("A disc with both barcodes matches a copy saved with only one of them")
    func eitherBarcodeIsDuplicate() async throws {
        try seed(item(upc: nil, ean: "0786936900001", title: nil))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.item(upc: "786936900001", ean: "0786936900001", title: nil))
        }
    }

    @Test("Another edition of a title you own names the formats you own")
    func sameTitleOtherEdition() async throws {
        let owned = try item(upc: "786936900001", ean: nil, title: zootopia)
        owned.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        try seed(owned)

        // A DVD of the same film: different barcode, same TMDB title.
        let dvd = try item(upc: "786936900099", ean: nil, title: zootopia)
        dvd.ownedFormats = [DiscFormat.dvd.rawValue]

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["4K UHD", "Blu-ray"])) {
            try await self.service.addToLibrary(dvd)
        }
    }

    @Test("Same barcode is reported before same title")
    func barcodeBeatsTitle() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.item(upc: "786936900001", ean: nil, title: self.zootopia))
        }
    }

    @Test("Add another copy saves a second copy of the same disc")
    func forcedDuplicateSaves() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))

        try await service.addToLibrary(item(upc: "786936900001", ean: nil, title: zootopia), forceDuplicate: true)

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 2)
    }

    @Test("Two different unmatched discs aren't duplicates of each other")
    func unmatchedDiscsAreNotDuplicates() async throws {
        try seed(item(upc: "0191329282809", ean: nil, title: nil))

        try await service.addToLibrary(item(upc: "043396648654", ean: nil, title: nil))

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 2)
    }

    @Test("A rejected duplicate leaves nothing behind")
    func rejectedDuplicateIsNotSaved() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))

        _ = try? await service.addToLibrary(item(upc: "786936900001", ean: nil, title: zootopia))

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 1)
    }

    // MARK: - Rescanning with a format the copy doesn't have (RMSTR-14)

    @Test("The same disc with its formats in another order is still a plain duplicate")
    func formatOrderDoesNotMatter() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.bluray.rawValue, DiscFormat.uhd.rawValue]

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(rescan)
        }
    }

    @Test("Rescanning with fewer formats than the copy has is a plain duplicate")
    func subsetOfFormatsIsDuplicate() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue]

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(rescan)
        }
    }

    @Test("Rescanning with a new format offers only the format the copy is missing")
    func newFormatIsOffered() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = [DiscFormat.uhd.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]

        await #expect(throws: LibraryError.extraFormat(formats: ["Blu-ray"])) {
            try await self.service.addToLibrary(rescan)
        }
    }

    @Test("A saved copy with no formats counts as owning none of them")
    func copyWithNoFormatsIsOfferedAll() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = nil
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue]

        await #expect(throws: LibraryError.extraFormat(formats: ["4K UHD"])) {
            try await self.service.addToLibrary(rescan)
        }
    }

    @Test("A rescan with no formats is still matched by its barcode")
    func rescanWithNoFormatsIsDuplicate() async throws {
        try seed(item(upc: "043396648654", ean: nil, title: nil))

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = nil

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(rescan)
        }
    }

    // MARK: - Another release of a title you own (RMSTR-17)

    @Test("A different barcode of a title you own is another release, even in the same format")
    func otherReleaseSameFormat() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        // The standalone Blu-ray after the one in a box set: two cases, two copies.
        let other = try disc(upc: "786936900099", title: zootopia, formats: [.bluray])

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["Blu-ray"])) {
            try await self.service.addToLibrary(other)
        }
    }

    @Test("Another release names every format owned of the title, once each, highest first")
    func otherReleaseCombinesCopies() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.dvd, .bluray]))
        try seed(disc(upc: "786936900002", title: zootopia, formats: [.bluray]))
        try seed(manualItem(title: zootopia, formats: [.uhd]))

        let other = try disc(upc: "786936900099", title: zootopia, formats: [.dvd])

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["4K UHD", "Blu-ray", "DVD"])) {
            try await self.service.addToLibrary(other)
        }
    }

    @Test("A barcode owned only as another title's copy isn't a duplicate of this title")
    func sameBarcodeOtherTitleSaves() async throws {
        // A box set: one barcode, one copy per title.
        try seed(disc(upc: "786936900001", title: shrek2, formats: [.bluray]))

        try await service.addToLibrary(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 2)
    }

    @Test("A barcode owned only as another title's copy still finds this title's other releases")
    func sameBarcodeOtherTitleFallsBackToTitle() async throws {
        try seed(disc(upc: "786936900001", title: shrek2, formats: [.bluray]))
        try seed(disc(upc: "786936900099", title: zootopia, formats: [.uhd]))

        let scan = try disc(upc: "786936900001", title: zootopia, formats: [.bluray])

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["4K UHD"])) {
            try await self.service.addToLibrary(scan)
        }
    }

    // MARK: - Several copies of one disc (RMSTR-17)

    @Test("If any copy of the disc already has every picked format, it's a plain duplicate")
    func oneCopyCoversTheFormats() async throws {
        try seed(disc(upc: "043396648654", title: zootopia, formats: [.bluray], addedDaysAgo: 1))
        try seed(disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray], addedDaysAgo: 2))

        let rescan = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray])

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(rescan)
        }
    }

    @Test("Formats split across two copies aren't a duplicate of either; one copy is offered the rest")
    func formatsSplitAcrossCopies() async throws {
        try seed(disc(upc: "043396648654", title: zootopia, formats: [.bluray], addedDaysAgo: 2))
        try seed(disc(upc: "043396648654", title: zootopia, formats: [.uhd], addedDaysAgo: 1))

        let rescan = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray])

        // Each copy is missing one format, so the newer (4K) copy is offered Blu-ray.
        await #expect(throws: LibraryError.extraFormat(formats: ["Blu-ray"])) {
            try await self.service.addToLibrary(rescan)
        }
    }

    @Test("The copy missing the fewest picked formats is offered, even when it's older")
    func fewestMissingBeatsNewest() async throws {
        try seed(disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray], addedDaysAgo: 5))
        try seed(disc(upc: "043396648654", title: zootopia, formats: [.dvd], addedDaysAgo: 1))

        let rescan = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray, .dvd])

        await #expect(throws: LibraryError.extraFormat(formats: ["DVD"])) {
            try await self.service.addToLibrary(rescan)
        }
    }

    @Test("Another title's copy with the same barcode is never compared")
    func otherTitleCopyIsIgnored() async throws {
        // The Shrek 2 copy would be the closer match if it counted.
        try seed(disc(upc: "043396648654", title: shrek2, formats: [.uhd, .bluray]))
        try seed(disc(upc: "043396648654", title: zootopia, formats: [.dvd]))

        let rescan = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray])

        await #expect(throws: LibraryError.extraFormat(formats: ["4K UHD", "Blu-ray"])) {
            try await self.service.addToLibrary(rescan)
        }
    }

    // MARK: - Adding by title search (RMSTR-17)

    @Test("A title search add in a format already owned is Already in your library")
    func manualSameFormatIsDuplicate() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.manualItem(title: self.zootopia, formats: [.bluray]))
        }
    }

    @Test("A title search add that overlaps an owned format at all is Already in your library")
    func manualPartialOverlapIsDuplicate() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.manualItem(title: self.zootopia, formats: [.uhd, .bluray]))
        }
    }

    @Test("A title search add overlapping a copy that was also added by search is Already in your library")
    func manualMatchesManual() async throws {
        try seed(manualItem(title: zootopia, formats: [.dvd]))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.manualItem(title: self.zootopia, formats: [.dvd]))
        }
    }

    @Test("A title search add in only new formats names the formats you own")
    func manualNoOverlapNamesOwnedFormats() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["Blu-ray"])) {
            try await self.service.addToLibrary(self.manualItem(title: self.zootopia, formats: [.uhd]))
        }
    }

    @Test("A title search add compares against every copy of the title")
    func manualComparesEveryCopy() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))
        try seed(disc(upc: "786936900002", title: zootopia, formats: [.dvd]))

        // Only the second copy has DVD.
        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(self.manualItem(title: self.zootopia, formats: [.dvd]))
        }
    }

    @Test("A title search add names every owned format once, highest first")
    func manualNamesCombinedFormats() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.dvd, .bluray]))
        try seed(disc(upc: "786936900002", title: zootopia, formats: [.bluray]))

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["Blu-ray", "DVD"])) {
            try await self.service.addToLibrary(self.manualItem(title: self.zootopia, formats: [.uhd]))
        }
    }

    @Test("A title search add of a title you don't own saves with no barcode")
    func manualNewTitleSaves() async throws {
        try seed(disc(upc: "786936900001", title: shrek2, formats: [.bluray]))

        try await service.addToLibrary(manualItem(title: zootopia, formats: [.bluray, .uhd]))

        let saved = try ModelContext(container).fetch(FetchDescriptor<Copy>(predicate: #Predicate { $0.tmdbId == "1084242" }))
        #expect(saved.count == 1)
        #expect(saved.first?.upc == nil)
        #expect(saved.first?.ean == nil)
        #expect(saved.first?.ownedFormats == ["4K UHD", "Blu-ray"])
    }

    @Test("A title search add of the same TMDB ID under the other kind isn't a duplicate")
    func manualOtherKindSaves() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        let show = TMDBTitle(tmdbId: "1084242", kind: .tv, name: "Not Zootopia")
        try await service.addToLibrary(manualItem(title: show, formats: [.bluray]))

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 2)
    }

    @Test("Add Another Copy saves a title search add despite the duplicate")
    func manualForcedDuplicateSaves() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        try await service.addToLibrary(manualItem(title: zootopia, formats: [.bluray]), forceDuplicate: true)

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 2)
    }

    // MARK: - TV seasons (RMSTR-79 AC 5)
    //
    // A TV copy of other seasons is another copy, not a duplicate: only owned
    // copies that share a season count. A complete series shares every season,
    // and so does an owned copy whose seasons aren't known.

    @Test("A scan of other seasons of a show you own saves as another copy")
    func otherSeasonsSaveAsAnotherCopy() async throws {
        try seed(tvDisc(upc: "883929815852", seasons: .specific(seasons: [7])))

        try await service.addToLibrary(tvDisc(upc: "883929838790", seasons: .specific(seasons: [8])))

        let copies = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(copies.count == 2)
        #expect(Set(copies.compactMap { $0.getSeasonScope() }) == [.specific(seasons: [7]), .specific(seasons: [8])])
    }

    @Test("A scan that shares a season with a copy you own names the formats you own")
    func overlappingSeasonsAreAnotherRelease() async throws {
        try seed(tvDisc(upc: "883929815852", seasons: .specific(seasons: [1, 2, 3]), formats: [.bluray]))

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["Blu-ray"])) {
            try await self.service.addToLibrary(self.tvDisc(upc: "883929838790", seasons: .specific(seasons: [3])))
        }
    }

    @Test("A scan of any seasons of a show you own in full names the formats you own")
    func ownedCompleteSeriesOverlapsAnySeason() async throws {
        try seed(tvDisc(upc: "883929815852", seasons: .complete, formats: [.dvd]))

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["DVD"])) {
            try await self.service.addToLibrary(self.tvDisc(upc: "883929838790", seasons: .specific(seasons: [2])))
        }
    }

    @Test("A complete series scan overlaps any seasons you own")
    func completeSeriesScanOverlapsOwnedSeasons() async throws {
        try seed(tvDisc(upc: "883929815852", seasons: .specific(seasons: [1]), formats: [.dvd]))

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["DVD"])) {
            try await self.service.addToLibrary(self.tvDisc(upc: "883929838790", seasons: .complete))
        }
    }

    @Test("An owned copy with no seasons set is treated as overlapping")
    func ownedCopyWithoutSeasonsOverlaps() async throws {
        try seed(tvDisc(upc: "883929815852", seasons: nil, formats: [.dvd]))

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["DVD"])) {
            try await self.service.addToLibrary(self.tvDisc(upc: "883929838790", seasons: .specific(seasons: [8])))
        }
    }

    @Test("A title search add of other seasons in a format you own saves")
    func titleSearchOtherSeasonsSaves() async throws {
        try seed(tvDisc(upc: "883929815852", seasons: .specific(seasons: [7]), formats: [.dvd]))

        try await service.addToLibrary(Copy(title: rickAndMorty, ownedFormats: [DiscFormat.dvd.rawValue], seasonScope: .specific(seasons: [8])))

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 2)
    }

    @Test("A title search add of a season you own in the same format is Already in your library")
    func titleSearchSameSeasonIsDuplicate() async throws {
        try seed(tvDisc(upc: "883929815852", seasons: .specific(seasons: [6, 7]), formats: [.dvd]))

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(Copy(title: self.rickAndMorty, ownedFormats: [DiscFormat.dvd.rawValue], seasonScope: .specific(seasons: [7])))
        }
    }

    @Test("Seasons don't change the rules for movies")
    func moviesIgnoreSeasons() async throws {
        try seed(disc(upc: "786936900001", title: zootopia, formats: [.bluray]))

        await #expect(throws: LibraryError.ownedInOtherFormats(formats: ["Blu-ray"])) {
            try await self.service.addToLibrary(self.disc(upc: "786936900002", title: self.zootopia, formats: [.uhd]))
        }
    }

    // MARK: - Adding formats to the existing copy

    @Test("Adding a format updates the saved copy instead of adding a second one")
    func addsMissingFormatToCopy() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = [DiscFormat.uhd.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        let updated = try await service.addFormatsToExistingCopy(rescan)

        // A separate context only sees what the main context actually saved.
        let saved = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(saved.count == 1, "Adding a format saved another copy")
        #expect(Set(saved.first?.ownedFormats ?? []) == ["4K UHD", "Blu-ray"])
        #expect(Set(updated.ownedFormats ?? []) == ["4K UHD", "Blu-ray"], "The returned copy doesn't have the merged formats")
    }

    @Test("Adding a format returns the saved copy, not the rescanned item")
    func returnsTheSavedCopy() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.dvd.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        let updated = try await service.addFormatsToExistingCopy(rescan)

        // The banner shows these formats, so they must be the copy's (DVD kept), not the rescan's.
        #expect(updated.persistentModelID == owned.persistentModelID, "Returned an object other than the saved copy")
        #expect(Set(updated.ownedFormats ?? []) == ["4K UHD", "DVD", "Blu-ray"])
    }

    @Test("A copy saved with no formats gets the missing ones")
    func fillsCopyWithNoFormats() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = nil
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.ownedFormats == ["4K UHD"])
    }

    @Test("A copy with no formats gets the missing ones highest first")
    func fillsCopyWithNoFormatsSorted() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = nil
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.bluray.rawValue, DiscFormat.uhd.rawValue]
        let updated = try await service.addFormatsToExistingCopy(rescan)

        #expect(updated.ownedFormats == ["4K UHD", "Blu-ray"])
    }

    @Test("Adding a format the copy already has changes nothing")
    func nothingMissingChangesNothing() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.ownedFormats == ["4K UHD", "Blu-ray"])
    }

    @Test("A copy with nothing missing keeps its formats in the order they were saved")
    func nothingMissingKeepsSavedOrder() async throws {
        // New saves are sorted highest first, but a copy from before that (or
        // seeded directly, as here) can still be in another order.
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = [DiscFormat.bluray.rawValue, DiscFormat.uhd.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.ownedFormats == ["Blu-ray", "4K UHD"], "A copy with nothing to add was rewritten")
    }

    @Test("A saved format the app doesn't recognise is kept, after the known ones")
    func unknownSavedFormatIsKeptLast() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: nil)
        owned.ownedFormats = ["BluRay", DiscFormat.dvd.rawValue]
        try seed(owned)

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue]
        let updated = try await service.addFormatsToExistingCopy(rescan)

        #expect(updated.ownedFormats == ["4K UHD", "DVD", "BluRay"])
    }

    @Test("Adding a format keeps the copy's saved edition snapshot")
    func addingFormatKeepsSnapshot() async throws {
        let owned = try item(upc: "043396648654", ean: nil, title: zootopia)
        owned.ownedFormats = [DiscFormat.uhd.rawValue]
        try seed(owned)
        let snapshot = owned.editionData

        let rescan = try item(upc: "043396648654", ean: nil, title: zootopia)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.editionData == snapshot, "Adding a format rewrote the saved edition")
    }

    @Test("With two copies of the disc, only one of them gets the format")
    func onlyOneCopyGetsTheFormat() async throws {
        for _ in 0..<2 {
            let copy = try item(upc: "043396648654", ean: nil, title: nil)
            copy.ownedFormats = [DiscFormat.uhd.rawValue]
            try seed(copy)
        }

        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        let saved = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(saved.count == 2)
        #expect(saved.filter { $0.ownedFormats?.contains("Blu-ray") == true }.count == 1, "The format went to more or fewer than one copy")
    }

    @Test("Formats go to the copy the dialog offered: the one missing the fewest")
    func addsToFewestMissingCopy() async throws {
        let fuller = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray], addedDaysAgo: 5)
        let dvdOnly = try disc(upc: "043396648654", title: zootopia, formats: [.dvd], addedDaysAgo: 1)
        try seed(fuller)
        try seed(dvdOnly)

        let rescan = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray, .dvd])
        let updated = try await service.addFormatsToExistingCopy(rescan)

        #expect(updated.persistentModelID == fuller.persistentModelID, "Formats went to a copy other than the one offered")
        #expect(updated.ownedFormats == ["4K UHD", "Blu-ray", "DVD"])
        #expect(dvdOnly.ownedFormats == ["DVD"], "The other copy was changed too")
    }

    @Test("When two copies are missing as many formats, the newer one gets them")
    func tieGoesToNewestCopy() async throws {
        let older = try disc(upc: "043396648654", title: zootopia, formats: [.bluray], addedDaysAgo: 2)
        let newer = try disc(upc: "043396648654", title: zootopia, formats: [.uhd], addedDaysAgo: 1)
        try seed(older)
        try seed(newer)

        let rescan = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray])
        let updated = try await service.addFormatsToExistingCopy(rescan)

        #expect(updated.persistentModelID == newer.persistentModelID)
        #expect(older.ownedFormats == ["Blu-ray"], "The older copy was changed too")
    }

    @Test("Another title's copy with the same barcode never gets the formats")
    func otherTitleCopyIsNotUpdated() async throws {
        let shrekCopy = try disc(upc: "043396648654", title: shrek2, formats: [.uhd])
        try seed(shrekCopy)

        let rescan = try disc(upc: "043396648654", title: zootopia, formats: [.uhd, .bluray])

        await #expect(throws: LibraryError.duplicateNotFound) {
            _ = try await self.service.addFormatsToExistingCopy(rescan)
        }
        #expect(shrekCopy.ownedFormats == ["4K UHD"])
    }

    @Test("Adding a format when no copy matches fails instead of pretending it worked")
    func noCopyToUpdateThrows() async throws {
        let rescan = try item(upc: "043396648654", ean: nil, title: nil)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]

        await #expect(throws: LibraryError.duplicateNotFound) {
            _ = try await self.service.addFormatsToExistingCopy(rescan)
        }
        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).isEmpty, "A copy was saved when there was nothing to update")
    }

    // MARK: - Finding by barcode

    @Test("Finds a copy by its UPC")
    func findsByUPC() async throws {
        try seed(item(upc: "786936900001", ean: "0786936900001", title: zootopia))

        let found = try service.findCopiesWithBarcode("786936900001")

        #expect(found?.map(\.tmdbId) == ["1084242"])
    }

    @Test("Finds a copy by its EAN, the same disc scanned as EAN-13")
    func findsByEAN() async throws {
        try seed(item(upc: "786936900001", ean: "0786936900001", title: zootopia))

        let found = try service.findCopiesWithBarcode("0786936900001")

        #expect(found?.map(\.tmdbId) == ["1084242"])
    }

    @Test("Finds a copy that only has an EAN")
    func findsEANOnlyCopy() async throws {
        try seed(item(upc: nil, ean: "5051892230476", title: nil))

        let found = try service.findCopiesWithBarcode("5051892230476")

        #expect(found?.count == 1)
    }

    @Test("Finds every copy of a disc, not just the first")
    func findsEveryCopyByBarcode() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))
        try seed(item(upc: "043396648654", ean: nil, title: nil))

        let found = try service.findCopiesWithBarcode("786936900001")

        #expect(found?.count == 2)
    }

    @Test("A barcode that isn't in the library finds nil, not an empty list")
    func unknownBarcode() async throws {
        try seed(item(upc: "786936900001", ean: "0786936900001", title: zootopia))

        let found = try service.findCopiesWithBarcode("043396648654")

        // nil is what lets the duplicate check fall back from the UPC to the EAN.
        #expect(found == nil)
    }

    @Test("No barcode never matches, even when saved copies are missing a UPC or EAN")
    func nilBarcodeFindsNothing() async throws {
        try seed(item(upc: nil, ean: "5051892230476", title: nil))
        try seed(item(upc: "043396648654", ean: nil, title: nil))

        let found = try service.findCopiesWithBarcode(nil)

        #expect(found == nil, "A missing barcode matched a copy whose UPC or EAN is also missing")
    }

    // MARK: - Finding by title

    @Test("Finds a copy of the same title by kind and TMDB ID, whatever the edition")
    func findsByTitle() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))

        let zootopia = try zootopia
        let found = try service.findCopiesByTitle(kind: zootopia.kind.rawValue, tmdbId: zootopia.tmdbId)

        #expect(found?.map(\.upc) == ["786936900001"])
    }

    @Test("Finds every copy of a title, across editions")
    func findsEveryCopyByTitle() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))
        try seed(item(upc: "786936900099", ean: nil, title: zootopia))
        try seed(manualItem(title: zootopia, formats: [.dvd]))

        let zootopia = try zootopia
        let found = try service.findCopiesByTitle(kind: zootopia.kind.rawValue, tmdbId: zootopia.tmdbId)

        #expect(found?.count == 3)
    }

    @Test("The same TMDB ID under the other kind is a different title")
    func kindIsPartOfTheKey() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))

        // TMDB IDs are only unique per kind (AGENTS.md §5).
        let found = try service.findCopiesByTitle(kind: "tv", tmdbId: "1084242")

        #expect(found == nil)
    }

    @Test("A title that isn't in the library finds nil, not an empty list")
    func unknownTitle() async throws {
        try seed(item(upc: "786936900001", ean: nil, title: zootopia))

        let found = try service.findCopiesByTitle(kind: "tv", tmdbId: "85271")

        #expect(found == nil)
    }

    @Test("An unmatched edition has no title, so it never matches other unmatched copies")
    func nilTitleFindsNothing() async throws {
        try seed(item(upc: "0191329282809", ean: nil, title: nil))

        let found = try service.findCopiesByTitle(kind: nil, tmdbId: nil)

        #expect(found == nil, "A missing title matched a saved copy that also has no TMDB match")
    }

    @Test("Half a title key never matches a copy that's missing the same half")
    func partialTitleKeyFindsNothing() async throws {
        let unmatched = try item(upc: "0191329282809", ean: nil, title: nil)
        unmatched.kind = "movie"
        try seed(unmatched)

        let found = try service.findCopiesByTitle(kind: "movie", tmdbId: nil)

        #expect(found == nil, "A kind with no TMDB ID matched a copy that also has no TMDB ID")
    }

    // MARK: - Matching an unmatched copy (RMSTR-74)

    @Test("A match stores the title's fields on the copy, and they're there after a relaunch")
    func matchStoresTitleFields() throws {
        let disc = try unmatchedDisc()
        try seed(disc)

        try service.updateTitle(disc, title: grinch)

        // A fresh context reads what was saved, as a relaunch would.
        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.tmdbId == "8871")
        #expect(saved.kind == "movie")
        #expect(saved.displayTitle == "Test edition", "The match renamed the copy; it keeps its retail title (RMSTR-75)")
        #expect(saved.title?.displayTitle == "How the Grinch Stole Christmas")
        #expect(saved.title?.tmdbId == "8871")
        #expect(saved.year == 2000)
        #expect(saved.posterURL == grinch.posterURL)
    }

    @Test("A match attaches the title to the saved edition and keeps the edition's own fields as stored")
    func matchAttachesTitleToEdition() throws {
        let disc = try unmatchedDisc()
        try seed(disc)

        try service.updateTitle(disc, title: grinch)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        let edition = try #require(saved.getEdition(), "The saved edition no longer decodes")
        #expect(edition.title?.tmdbId == "8871")
        #expect(edition.title?.name == "How the Grinch Stole Christmas")
        #expect(edition.upcTitle == "Test edition", "The match changed the edition's retail title")
        #expect(edition.format == .uhd, "The match changed the edition's format")
        #expect(edition.barcodes.upc == "0191329282809", "The match changed the edition's barcode")
        #expect(saved.upc == "0191329282809")
        #expect(saved.ownedFormats == [DiscFormat.uhd.rawValue], "The match changed the formats owned")
    }

    @Test("A match stores the picked title's poster for the copy")
    func matchRequestsPoster() async throws {
        let disc = try unmatchedDisc()
        try seed(disc)

        try service.updateTitle(disc, title: grinch)

        let request = try #require(await posters.waitForSave(), "No poster was requested after the match")
        #expect(request.id == disc.title?.persistentModelID, "The poster wasn't requested for the copy's new title")
        #expect(request.url == grinch.posterURL)
    }

    @Test("A title with no poster or year keeps the copy's own")
    func matchKeepsPosterAndYearTheTitleLacks() throws {
        let disc = try unmatchedDisc()
        let retailCover = URL(string: "https://imagestorage.org/0191329282809.jpg")
        disc.posterURL = retailCover
        disc.year = 2000
        try seed(disc)

        try service.updateTitle(disc, title: TMDBTitle(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas"))

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.posterURL == retailCover, "The retail cover was dropped for a title with no poster")
        #expect(saved.year == 2000, "The year was dropped for a title with no year")
        #expect(saved.title?.displayTitle == "How the Grinch Stole Christmas")
        #expect(saved.title?.posterURL == retailCover, "The new title has no poster to show")
    }

    @Test("Matching a disc to a title already owned keeps it as a separate copy, with no error")
    func matchToOwnedTitleKeepsBothCopies() throws {
        // Decided 2026-12-02: the disc is already in the library, so the match
        // only names it. RMSTR-75 shows copies of a title under one card.
        let owned = try item(upc: "786936900001", ean: nil, title: grinch)
        owned.ownedFormats = [DiscFormat.bluray.rawValue]
        try seed(owned)
        let disc = try unmatchedDisc()
        try seed(disc)

        try service.updateTitle(disc, title: grinch)

        let copies = try #require(try service.findCopiesByTitle(kind: "movie", tmdbId: "8871"))
        #expect(copies.count == 2)
        let all = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(all.count == 2, "The match merged or removed a copy")
        let other = try #require(all.first { $0.upc == "786936900001" })
        #expect(other.ownedFormats == [DiscFormat.bluray.rawValue], "The match changed the other copy")
    }

    @Test("A match leaves the library's other copies alone")
    func matchLeavesOtherCopies() throws {
        let other = try item(upc: "786936900001", ean: nil, title: shrek2)
        try seed(other)
        let disc = try unmatchedDisc()
        try seed(disc)

        try service.updateTitle(disc, title: grinch)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first { $0.upc == "786936900001" })
        #expect(saved.tmdbId == "809")
        #expect(saved.getEdition()?.title?.name == "Shrek 2")
    }

    @Test("A copy whose saved edition doesn't decode still gets the title, and its edition data is left as it was")
    func matchWithUndecodableEdition() throws {
        let disc = try unmatchedDisc()
        // As if Edition changed in a way this older saved copy doesn't match.
        let unreadable = Data(#"{ "not": "an edition" }"#.utf8)
        disc.editionData = unreadable
        try seed(disc)

        try service.updateTitle(disc, title: grinch)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.tmdbId == "8871")
        #expect(saved.title?.displayTitle == "How the Grinch Stole Christmas")
        #expect(saved.editionData == unreadable, "The unreadable edition was overwritten: \(saved.editionData.map { String(decoding: $0, as: UTF8.self) } ?? "nil")")
    }

    @Test("A copy with no saved edition gets the title without gaining an edition")
    func matchWithoutEdition() throws {
        // A title search add has no edition; nothing in the UI matches one
        // today, but the copy must not start reading as a scanned disc.
        let copy = Copy(upc: nil, ean: nil, kind: nil, tmdbId: nil, ownedFormats: [DiscFormat.bluray.rawValue], edition: nil)
        try seed(copy)

        try service.updateTitle(copy, title: grinch)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.tmdbId == "8871")
        #expect(saved.editionData == nil, "An edition was written for a copy that had none: \(saved.editionData.map { String(decoding: $0, as: UTF8.self) } ?? "nil")")
    }

    // MARK: - Titles and their copies (RMSTR-75)

    @Test("Two copies of one TMDB title are saved under one title")
    func copiesShareATitle() async throws {
        try await service.addToLibrary(disc(upc: "786936900001", title: grinch, formats: [.uhd]))
        try await service.addToLibrary(disc(upc: "786936900002", title: grinch, formats: [.dvd]), forceDuplicate: true)

        let titles = try ModelContext(container).fetch(FetchDescriptor<Title>())
        #expect(titles.count == 1, "One title became \(titles.count) cards")
        let title = try #require(titles.first)
        #expect(title.copies.count == 2)
        #expect(title.tmdbId == "8871")
        #expect(title.kind == Kind.movie.rawValue)
        #expect(title.displayTitle == "How the Grinch Stole Christmas", "The title isn't named by its TMDB name")
    }

    @Test("A title search add joins the title its scanned copies are under")
    func titleSearchAddJoinsTitle() async throws {
        try await service.addToLibrary(disc(upc: "786936900001", title: grinch, formats: [.uhd]))
        try await service.addToLibrary(manualItem(title: grinch, formats: [.dvd]), forceDuplicate: true)

        let titles = try ModelContext(container).fetch(FetchDescriptor<Title>())
        #expect(titles.count == 1)
        #expect(titles.first?.copies.count == 2)
    }

    @Test("The same TMDB ID under the other kind is a separate title")
    func otherKindIsAnotherTitle() async throws {
        try await service.addToLibrary(manualItem(title: TMDBTitle(tmdbId: "100", kind: .movie, name: "A Movie"), formats: [.dvd]))
        try await service.addToLibrary(manualItem(title: TMDBTitle(tmdbId: "100", kind: .tv, name: "A Show"), formats: [.dvd]))

        #expect(try ModelContext(container).fetch(FetchDescriptor<Title>()).count == 2)
    }

    @Test("Unmatched discs each get a title of their own, named by their retail title")
    func unmatchedDiscsAreSeparateTitles() async throws {
        try await service.addToLibrary(item(upc: "0191329282809", ean: nil, title: nil))
        try await service.addToLibrary(item(upc: "786936900009", ean: nil, title: nil))

        let titles = try ModelContext(container).fetch(FetchDescriptor<Title>())
        #expect(titles.count == 2, "Two unmatched discs were grouped as one title")
        #expect(titles.allSatisfy { $0.tmdbId == nil && $0.copies.count == 1 })
        #expect(titles.allSatisfy { $0.displayTitle == "Test edition" })
    }

    @Test("Deleting one of two copies of a title keeps the title, with the other copy")
    func deleteOneCopyKeepsTitle() async throws {
        let first = try disc(upc: "786936900001", title: grinch, formats: [.uhd])
        let second = try disc(upc: "786936900002", title: grinch, formats: [.dvd])
        try await service.addToLibrary(first)
        try await service.addToLibrary(second, forceDuplicate: true)

        try service.deleteFromLibrary(first)

        let context = ModelContext(container)
        let titles = try context.fetch(FetchDescriptor<Title>())
        #expect(titles.count == 1, "The title went with one of its copies")
        #expect(titles.first?.copies.map(\.upc) == ["786936900002"])
        #expect(try context.fetch(FetchDescriptor<Copy>()).count == 1)
    }

    @Test("Deleting a title's last copy removes the title, so no empty card is left")
    func deleteLastCopyRemovesTitle() async throws {
        let first = try disc(upc: "786936900001", title: grinch, formats: [.uhd])
        let second = try disc(upc: "786936900002", title: grinch, formats: [.dvd])
        try await service.addToLibrary(first)
        try await service.addToLibrary(second, forceDuplicate: true)

        try service.deleteFromLibrary(first)
        try service.deleteFromLibrary(second)

        let context = ModelContext(container)
        #expect(try context.fetch(FetchDescriptor<Title>()).isEmpty, "An empty title was left behind")
        #expect(try context.fetch(FetchDescriptor<Copy>()).isEmpty)
    }

    @Test("Deleting a title's last copy leaves other titles alone")
    func deleteLastCopyLeavesOtherTitles() async throws {
        let grinchDisc = try disc(upc: "786936900001", title: grinch, formats: [.uhd])
        try await service.addToLibrary(grinchDisc)
        try await service.addToLibrary(disc(upc: "786936900003", title: shrek2, formats: [.bluray]))

        try service.deleteFromLibrary(grinchDisc)

        let titles = try ModelContext(container).fetch(FetchDescriptor<Title>())
        #expect(titles.map(\.tmdbId) == ["809"])
        #expect(titles.first?.copies.count == 1)
    }

    @Test("Deleting a title removes every copy of it")
    func deleteTitleRemovesCopies() async throws {
        try await service.addToLibrary(disc(upc: "786936900001", title: grinch, formats: [.uhd]))
        try await service.addToLibrary(disc(upc: "786936900002", title: grinch, formats: [.dvd]), forceDuplicate: true)
        try await service.addToLibrary(disc(upc: "786936900003", title: shrek2, formats: [.bluray]))
        let title = try #require(try service.findTitle(kind: Kind.movie.rawValue, tmdbId: "8871"))

        try service.deleteFromLibrary(title)

        let context = ModelContext(container)
        #expect(try context.fetch(FetchDescriptor<Title>()).map(\.tmdbId) == ["809"])
        #expect(try context.fetch(FetchDescriptor<Copy>()).map(\.upc) == ["786936900003"], "A copy outlived its title")
    }

    @Test("Finds a title by kind and TMDB ID, and nothing for an unmatched key")
    func findTitle() async throws {
        try await service.addToLibrary(disc(upc: "786936900001", title: grinch, formats: [.uhd]))

        #expect(try service.findTitle(kind: Kind.movie.rawValue, tmdbId: "8871")?.displayTitle == grinch.name)
        #expect(try service.findTitle(kind: Kind.tv.rawValue, tmdbId: "8871") == nil)
        #expect(try service.findTitle(kind: Kind.movie.rawValue, tmdbId: nil) == nil)
    }

    @Test("Matching an unmatched disc to a title already owned moves it under that title, and drops its old one")
    func matchMovesCopyToOwnedTitle() async throws {
        try await service.addToLibrary(disc(upc: "786936900001", title: grinch, formats: [.bluray]))
        let unmatched = try unmatchedDisc()
        try await service.addToLibrary(unmatched)
        #expect(try ModelContext(container).fetch(FetchDescriptor<Title>()).count == 2, "The test needs the unmatched disc on its own card")

        try service.updateTitle(unmatched, title: grinch)

        let titles = try ModelContext(container).fetch(FetchDescriptor<Title>())
        #expect(titles.count == 1, "The unmatched disc's empty title was left behind as a card")
        #expect(titles.first?.tmdbId == "8871")
        #expect(titles.first?.copies.count == 2)
    }

    @Test("Matching an unmatched disc to a new title replaces its old title")
    func matchToNewTitleReplacesOldTitle() async throws {
        let unmatched = try unmatchedDisc()
        try await service.addToLibrary(unmatched)

        try service.updateTitle(unmatched, title: grinch)

        let titles = try ModelContext(container).fetch(FetchDescriptor<Title>())
        #expect(titles.map(\.tmdbId) == ["8871"], "Titles after the match: \(titles.map(\.displayTitle))")
    }

    // MARK: - Helpers

    /// Saves straight into the container, so the lookup tests don't depend on
    /// addToLibrary's own duplicate checks.
    private func seed(_ item: Copy) throws {
        container.mainContext.insert(item)
        try container.mainContext.save()
    }

    private var zootopia: TMDBTitle {
        get throws { try Fixtures.decode(Fixtures.comboPack).title! }
    }

    /// The title the Grinch disc (0191329282809) is matched to in RMSTR-74.
    private let grinch = TMDBTitle(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas", year: 2000,
                               posterURL: URL(string: "https://image.tmdb.org/t/p/w500/1WZbbPApEivA421gCOluuzMMKCk.jpg"))

    /// A scanned disc whose title wasn't matched, as the Grinch disc saves.
    private func unmatchedDisc() throws -> Copy {
        try item(upc: "0191329282809", ean: nil, title: nil)
    }

    /// A second title, for barcodes shared by several titles (a box set).
    private let shrek2 = TMDBTitle(tmdbId: "809", kind: .movie, name: "Shrek 2")

    /// A scanned disc with the formats under test, added the given number of
    /// days ago (the tie-break between equally good copies is the newest).
    private func disc(upc: String, title: TMDBTitle, formats: [DiscFormat], addedDaysAgo: Int = 0) throws -> Copy {
        let disc = try item(upc: upc, ean: nil, title: title)
        disc.ownedFormats = formats.map(\.rawValue)
        disc.dateAdded = Date.now.addingTimeInterval(TimeInterval(-addedDaysAgo * 86_400))
        return disc
    }

    private let rickAndMorty = TMDBTitle(tmdbId: "60625", kind: .tv, name: "Rick and Morty")

    /// A scanned Rick and Morty disc covering the given seasons (nil: not set).
    private func tvDisc(upc: String, seasons: SeasonScope?, formats: [DiscFormat] = [.dvd]) throws -> Copy {
        let disc = try disc(upc: upc, title: rickAndMorty, formats: formats)
        try disc.setSeasonScope(seasons)
        return disc
    }

    /// A copy added by title search (RMSTR-17): a title and formats, with no
    /// barcode and no edition.
    private func manualItem(title: TMDBTitle, formats: [DiscFormat]) -> Copy {
        Copy(
            upc: nil,
            ean: nil,
            kind: title.kind.rawValue,
            tmdbId: title.tmdbId,
            ownedFormats: formats.map(\.rawValue),
            edition: nil
        )
    }

    /// A library entry built the way ConfirmScanViewModel builds one, from an
    /// edition with just the barcodes and TMDB title under test.
    private func item(upc: String?, ean: String?, title: TMDBTitle?) throws -> Copy {
        let edition = try edition(upc: upc, ean: ean, title: title)
        return Copy(
            upc: edition.barcodes.upc,
            ean: edition.barcodes.ean,
            kind: edition.title?.kind.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: [DiscFormat.uhd.rawValue],
            edition: edition
        )
    }

    private func edition(upc: String?, ean: String?, title: TMDBTitle?) throws -> Edition {
        var barcodes: [String] = []
        if let upc { barcodes.append(#""upc": "\#(upc)""#) }
        if let ean { barcodes.append(#""ean": "\#(ean)""#) }

        var titleJSON = ""
        if let title {
            titleJSON = #""title": { "tmdbId": "\#(title.tmdbId)", "kind": "\#(title.kind.rawValue)", "name": "\#(title.name)" },"#
        }

        return try Fixtures.decode("""
        {
          "id": "\(ean ?? upc ?? "unknown")",
          "upcTitle": "Test edition",
          "barcodes": { \(barcodes.joined(separator: ", ")) },
          "format": "4K UHD",
          "packaging": {},
          "editionFlags": {},
          \(titleJSON)
          "unmatchedTitle": \(title == nil)
        }
        """)
    }
}
