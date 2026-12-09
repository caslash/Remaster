//
//  ConfirmScanViewModelTests.swift
//  RemasterTests
//
//  The confirm sheet's logic (RMSTR-14): the "Format you own" picker, the
//  combo-pack toggle and the formats that get saved, plus the HDR row and the
//  summary card's chip. The Edition row's text is Edition.editionText, tested in
//  EditionTextTests. Picking a title for an unmatched disc (RMSTR-74) is at the
//  end: the chip, what's kept from the disc, and what a save stores.
//
//  Editions are built from small JSON bodies so each test states exactly the
//  fields it depends on. Absent means unknown (backend/docs/edition-schema.md).
//
//  Each test registers an in-memory container, a stand-in poster store and a
//  LibraryService built on them, so the tests that save never touch the app's
//  real store or download a poster.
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
@Suite("ConfirmScanViewModel", .container)
struct ConfirmScanViewModelTests {
    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Copy.self, configurations: configuration)
        let posters = RecordingPosterStore()
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        // libraryService is a singleton, so without this the view model could
        // get a LibraryService another test created against its own store.
        let service = LibraryService()
        Container.shared.libraryService.register { service }
    }

    // MARK: - Format you own and the combo-pack toggle

    @Test("The picker starts on the format the lookup reported")
    func pickerStartsOnLookupFormat() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.comboPack))

        #expect(viewModel.discFormat == .uhd)
    }

    @Test("A 4K + Blu-ray combo with 4K picked offers Blu-ray and saves both")
    func comboWithLookupFormatPicked() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.comboPack))

        #expect(viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.secondFormatName == "Blu-ray")
        #expect(viewModel.includesOtherFormats)
        #expect(viewModel.ownedFormats == [.uhd, .bluray])
    }

    @Test("Picking the combo's other disc offers the rest of the set")
    func comboWithOtherDiscPicked() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.comboPack))

        viewModel.discFormat = .bluray

        #expect(viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.secondFormatName == "4K UHD")
        #expect(viewModel.ownedFormats == [.bluray, .uhd])
    }

    @Test("Picking a format that isn't in the set hides the toggle and saves only that format")
    func formatOutsideSetHidesToggle() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.comboPack))

        viewModel.discFormat = .dvd

        #expect(!viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.includesOtherFormats, "The toggle value is on, but hidden, so it mustn't count")
        #expect(viewModel.ownedFormats == [.dvd])
    }

    @Test("Turning the toggle off saves only the picked format")
    func toggleOffSavesPickedFormat() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.comboPack))

        viewModel.includesOtherFormats = false

        #expect(viewModel.selectedFormatIncludedAndHasLeftover, "The toggle stays visible when switched off")
        #expect(viewModel.ownedFormats == [.uhd])
    }

    @Test("Changing the picked format switches the toggle back on")
    func pickerChangeResetsToggle() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.comboPack))
        viewModel.includesOtherFormats = false

        viewModel.discFormat = .bluray

        #expect(viewModel.includesOtherFormats)
        #expect(viewModel.ownedFormats == [.bluray, .uhd])
    }

    @Test("Two discs of the same format aren't a combo pack")
    func sameFormatDiscsAreNotCombo() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(
            format: "4K UHD",
            discs: ["4K UHD", "4K UHD"]
        ))

        #expect(!viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.secondFormatName == nil)
        #expect(viewModel.ownedFormats == [.uhd])
    }

    @Test("Fourteen DVDs are still one format")
    func manyDiscsOneFormat() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.fourteenDVDs))

        #expect(!viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.ownedFormats == [.dvd])
    }

    @Test("With no format reported, nothing is picked, the toggle is hidden and nothing would be saved")
    func unknownFormat() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(
            format: nil,
            discs: ["4K UHD", "Blu-ray"]
        ))

        #expect(viewModel.discFormat == nil)
        #expect(!viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.secondFormatName == nil)
        #expect(viewModel.ownedFormats.isEmpty)
    }

    @Test("Once a format is picked for an edition with no reported format, the toggle appears")
    func unknownFormatThenPicked() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(
            format: nil,
            discs: ["4K UHD", "Blu-ray"]
        ))

        viewModel.discFormat = .uhd

        #expect(viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.secondFormatName == "Blu-ray")
        #expect(viewModel.ownedFormats == [.uhd, .bluray])
    }

    @Test("A three-format set lists both leftovers and saves all three")
    func threeFormatSet() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(
            format: "4K UHD",
            discs: ["4K UHD", "Blu-ray", "DVD"]
        ))

        #expect(viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.secondFormatName == "DVD, Blu-ray")
        #expect(Set(viewModel.ownedFormats) == [.uhd, .bluray, .dvd])
        #expect(viewModel.ownedFormats.first == .uhd, "The picked format comes first")
    }

    @Test("A thin record with no disc list has no toggle and saves the picked format")
    func noDiscContents() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.sdrBluray))

        #expect(!viewModel.selectedFormatIncludedAndHasLeftover)
        #expect(viewModel.secondFormatName == nil)
        #expect(viewModel.ownedFormats == [.bluray])
    }

    // MARK: - HDR row

    @Test("The HDR row tells unknown apart from SDR", arguments: [
        HDRCase(json: nil, expected: "Unknown"),
        HDRCase(json: "[]", expected: "SDR"),
        HDRCase(json: #"["HDR10"]"#, expected: "HDR10"),
        HDRCase(json: #"["Dolby Vision", "HDR10"]"#, expected: "Dolby Vision, HDR10"),
    ])
    func hdrText(_ testCase: HDRCase) throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(hdr: testCase.json))

        #expect(viewModel.hdrFormats == testCase.expected)
    }

    // MARK: - Summary card chip

    @Test("An unmatched title shows Title not confirmed, never Some details missing")
    func unmatchedTitle() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(matched: false, hdr: nil, packaging: "{}"))

        #expect(viewModel.titleNotConfirmed)
        #expect(!viewModel.someDetailsMissing)
    }

    @Test("A matched edition with HDR and packaging known shows no chip")
    func matchedAndComplete() throws {
        let viewModel = ConfirmScanViewModel(edition: try Fixtures.decode(Fixtures.comboPack))

        #expect(!viewModel.titleNotConfirmed)
        #expect(!viewModel.someDetailsMissing)
    }

    @Test("A matched edition is missing details when HDR or packaging is unknown", arguments: [
        DetailsCase("HDR unknown", hdr: nil, packaging: #"{ "steelbook": true }"#, missing: true),
        DetailsCase("Packaging empty", hdr: "[]", packaging: "{}", missing: true),
        DetailsCase("Packaging absent", hdr: "[]", packaging: nil, missing: true),
        DetailsCase("SDR and an explicit false are both known", hdr: "[]", packaging: #"{ "slipcover": false }"#, missing: false),
    ])
    func someDetailsMissing(_ testCase: DetailsCase) throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(
            matched: true,
            hdr: testCase.hdr,
            packaging: testCase.packaging
        ))

        #expect(!viewModel.titleNotConfirmed)
        #expect(viewModel.someDetailsMissing == testCase.missing)
    }

    // MARK: - Picking a title for an unmatched disc (RMSTR-74)

    @Test("Picking a title clears Title not confirmed")
    func pickClearsTitleNotConfirmed() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(matched: false))
        #expect(viewModel.titleNotConfirmed)

        viewModel.updateEditionTitle(Self.grinch)

        #expect(!viewModel.titleNotConfirmed)
        #expect(viewModel.edition.title == Self.grinch)
    }

    @Test("After a pick, Some details missing follows the disc's HDR and packaging", arguments: [
        DetailsCase("HDR unknown", hdr: nil, packaging: #"{ "steelbook": true }"#, missing: true),
        DetailsCase("Packaging empty", hdr: "[]", packaging: "{}", missing: true),
        DetailsCase("SDR and an explicit false are both known", hdr: "[]", packaging: #"{ "slipcover": false }"#, missing: false),
    ])
    func pickShowsSomeDetailsMissing(_ testCase: DetailsCase) throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(
            matched: false,
            hdr: testCase.hdr,
            packaging: testCase.packaging
        ))

        viewModel.updateEditionTitle(Self.grinch)

        #expect(viewModel.someDetailsMissing == testCase.missing)
    }

    @Test("A pick leaves the disc's own details as scanned")
    func pickKeepsDiscDetails() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(
            format: "4K UHD",
            discs: ["4K UHD", "Blu-ray"],
            matched: false,
            hdr: #"["Dolby Vision"]"#,
            packaging: #"{ "steelbook": true }"#
        ))
        let before = viewModel.edition

        viewModel.updateEditionTitle(Self.grinch)

        let after = viewModel.edition
        #expect(after.upcTitle == before.upcTitle)
        #expect(after.barcodes.upc == before.barcodes.upc)
        #expect(after.barcodes.ean == before.barcodes.ean)
        #expect(after.format == before.format)
        #expect(after.hdr == before.hdr)
        #expect(after.packaging?.steelbook == true)
        #expect(after.discContents?.map(\.format) == before.discContents?.map(\.format))
        #expect(after.year == before.year)
        #expect(after.kind == before.kind)
        #expect(viewModel.discFormat == .uhd)
        #expect(viewModel.ownedFormats == [.uhd, .bluray])
    }

    @Test("Saving after a pick stores the picked title and keeps the disc's barcode and retail title")
    func saveAfterPickStoresTitle() async throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(matched: false))
        viewModel.updateEditionTitle(Self.grinch)

        viewModel.saveToLibrary()
        await waitUntil("the save to finish") { viewModel.savedCopy != nil || viewModel.error != nil || viewModel.isDuplicate }

        let item = try #require(viewModel.savedCopy, "Not saved: error \(String(describing: viewModel.error)), library error \(String(describing: viewModel.libraryError))")
        #expect(item.tmdbId == "8871")
        #expect(item.kind == Kind.movie.rawValue)
        // RMSTR-75: the copy keeps the disc's retail title; its Title has the pick's name.
        #expect(item.displayTitle == "Test Edition")
        #expect(item.title?.displayTitle == "How the Grinch Stole Christmas")
        #expect(item.year == 2000)
        #expect(item.posterURL == Self.grinch.posterURL)
        #expect(item.upc == "000000000000")

        let stored = try #require(item.getEdition())
        #expect(stored.title == Self.grinch)
        #expect(stored.upcTitle == "Test Edition")
    }

    @Test("A picked title I already own gets the same already-in-your-library handling as a scan")
    func pickedTitleAlreadyOwned() async throws {
        let owned = Copy(title: Self.grinch, ownedFormats: [DiscFormat.bluray.rawValue])
        try await Container.shared.libraryService().addToLibrary(owned, forceDuplicate: false)

        let viewModel = ConfirmScanViewModel(edition: try edition(format: "4K UHD", matched: false))
        viewModel.updateEditionTitle(Self.grinch)

        viewModel.saveToLibrary()
        await waitUntil("the save to finish") { viewModel.savedCopy != nil || viewModel.error != nil || viewModel.isDuplicate }

        #expect(viewModel.isDuplicate)
        #expect(viewModel.libraryError == .ownedInOtherFormats(formats: [DiscFormat.bluray.rawValue]))
        #expect(viewModel.savedCopy == nil)
    }

    @Test("Without a pick, an unmatched disc saves with no title")
    func saveWithoutPick() async throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(matched: false))

        viewModel.saveToLibrary()
        await waitUntil("the save to finish") { viewModel.savedCopy != nil || viewModel.error != nil || viewModel.isDuplicate }

        let item = try #require(viewModel.savedCopy)
        #expect(item.tmdbId == nil)
        #expect(item.kind == nil)
        #expect(item.displayTitle == "Test Edition")
        #expect(try #require(item.getEdition()).title == nil)
    }

    // MARK: - Other copies of the title (RMSTR-73)
    //
    // The edition from `edition()` has UPC 000000000000 and TMDB movie "1".
    // A copy of that title counts as another copy unless one of its barcodes
    // is the scanned one; those set hasBarcodeMatch instead, so the normal
    // check (and the "Already in your library" page) still runs.

    @Test("With no copies of the title there's no other copy and no barcode match")
    func noCopiesOfTheTitle() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicates?.isEmpty ?? true)
        #expect(!viewModel.hasBarcodeMatch)
        #expect(viewModel.titleDuplicateOwnedFormats.isEmpty)
    }

    @Test("A copy added by title search (no barcode) is another copy")
    func copyWithNoBarcodeIsAnotherCopy() throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.bluray.rawValue]))

        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicates?.count == 1)
        #expect(!viewModel.hasBarcodeMatch)
        #expect(viewModel.titleDuplicateOwnedFormats == [DiscFormat.bluray.rawValue])
    }

    @Test("A copy with a different barcode is another copy")
    func copyWithOtherBarcodeIsAnotherCopy() throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.dvd.rawValue], barcode: "111111111111"))

        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicates?.count == 1)
        #expect(!viewModel.hasBarcodeMatch)
    }

    @Test("A copy with the scanned UPC isn't another copy; it's a barcode match")
    func copyWithScannedUPCIsABarcodeMatch() throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.uhd.rawValue], barcode: "000000000000"))

        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicates?.isEmpty ?? true)
        #expect(viewModel.hasBarcodeMatch)
    }

    @Test("A copy that stored the scanned barcode as its EAN is still a barcode match")
    func copyWithScannedBarcodeAsEANIsABarcodeMatch() throws {
        let copy = Copy(title: Self.testTitle, ownedFormats: [DiscFormat.uhd.rawValue])
        copy.ean = "000000000000"
        try seed(copy)

        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicates?.isEmpty ?? true)
        #expect(viewModel.hasBarcodeMatch)
    }

    @Test("With a same-barcode copy and another copy, the other copy is listed and the barcode match is kept")
    func bothKindsOfCopy() throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.uhd.rawValue], barcode: "000000000000"))
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.dvd.rawValue]))

        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicates?.count == 1)
        #expect(viewModel.hasBarcodeMatch)
        #expect(viewModel.titleDuplicateOwnedFormats == [DiscFormat.dvd.rawValue])
    }

    @Test("The formats of every other copy are listed once each, highest first")
    func otherCopyFormatsAreMergedAndSorted() throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.bluray.rawValue]))
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.bluray.rawValue, DiscFormat.uhd.rawValue], barcode: "111111111111"))

        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicateOwnedFormats == [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue])
    }

    @Test("Copies of a different title aren't other copies")
    func otherTitleIsIgnored() throws {
        try seed(Copy(title: Self.grinch, ownedFormats: [DiscFormat.bluray.rawValue]))

        let viewModel = ConfirmScanViewModel(edition: try edition())

        #expect(viewModel.titleDuplicates?.isEmpty ?? true)
        #expect(!viewModel.hasBarcodeMatch)
    }

    @Test("An unmatched disc has no title to look up, so no other copies")
    func unmatchedDiscHasNoOtherCopies() throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.bluray.rawValue]))

        let viewModel = ConfirmScanViewModel(edition: try edition(matched: false))

        #expect(viewModel.titleDuplicates?.isEmpty ?? true)
        #expect(!viewModel.hasBarcodeMatch)
    }

    @Test("Picking another title looks again and drops the old title's barcode match")
    func pickingATitleLooksAgain() throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.uhd.rawValue], barcode: "000000000000"))
        try seed(Copy(title: Self.grinch, ownedFormats: [DiscFormat.dvd.rawValue]))

        let viewModel = ConfirmScanViewModel(edition: try edition())
        #expect(viewModel.hasBarcodeMatch)

        viewModel.updateEditionTitle(Self.grinch)

        #expect(!viewModel.hasBarcodeMatch)
        #expect(viewModel.titleDuplicates?.count == 1)
        #expect(viewModel.titleDuplicateOwnedFormats == [DiscFormat.dvd.rawValue])
    }

    @Test("Saving another copy skips the duplicate check and saves")
    func saveAnotherCopyWithRetry() async throws {
        try seed(Copy(title: Self.testTitle, ownedFormats: [DiscFormat.bluray.rawValue]))
        let viewModel = ConfirmScanViewModel(edition: try edition())

        viewModel.saveToLibrary(isRetry: true)
        await waitUntil("the save to finish") { viewModel.savedCopy != nil || viewModel.error != nil || viewModel.isDuplicate }

        #expect(viewModel.savedCopy != nil)
        #expect(!viewModel.isDuplicate)
    }

    @Test("The same barcode again opens the owned page, not the dialog")
    func sameBarcodeSetsDuplicateItem() async throws {
        let first = ConfirmScanViewModel(edition: try edition())
        first.saveToLibrary()
        await waitUntil("the first save") { first.savedCopy != nil || first.error != nil || first.isDuplicate }
        try #require(first.savedCopy != nil)

        let viewModel = ConfirmScanViewModel(edition: try edition())
        viewModel.saveToLibrary()
        await waitUntil("the duplicate check") { viewModel.duplicateCopy != nil || viewModel.savedCopy != nil || viewModel.isDuplicate }

        #expect(viewModel.duplicateCopy?.upc == "000000000000")
        #expect(!viewModel.isDuplicate)
        #expect(viewModel.libraryError == .duplicate)
        #expect(viewModel.savedCopy == nil)
    }

    /// The title `edition()` is matched to.
    private static let testTitle = TMDBTitle(tmdbId: "1", kind: .movie, name: "Test", year: nil, posterURL: nil)

    private func seed(_ item: Copy) throws {
        let context = Container.shared.modelContainer().mainContext
        context.insert(item)
        try context.save()
    }

    /// The search result the Grinch disc is matched to in the simulated
    /// search (ios/Mocks/Titles.bundle/grinch.json).
    private static let grinch = TMDBTitle(
        tmdbId: "8871",
        kind: .movie,
        name: "How the Grinch Stole Christmas",
        year: 2000,
        posterURL: URL(string: "https://image.tmdb.org/t/p/w500/1WZbbPApEivA421gCOluuzMMKCk.jpg")
    )

    // MARK: - Helpers

    /// A normalized edition body with only the fields these tests care about.
    /// A `nil` argument leaves that key out of the JSON, which the schema
    /// reads as unknown.
    private func edition(
        format: String? = "4K UHD",
        discs: [String]? = nil,
        matched: Bool = true,
        hdr: String? = "[]",
        packaging: String? = "{}",
        flags: String = "{}"
    ) throws -> Edition {
        var fields: [String] = [
            #""id": "0000000000000""#,
            #""barcodes": { "upc": "000000000000" }"#,
            #""upcTitle": "Test Edition""#,
            #""editionFlags": \#(flags)"#,
        ]
        if let format { fields.append(#""format": "\#(format)""#) }
        if let discs {
            let list = discs.map { #"{ "format": "\#($0)" }"# }.joined(separator: ", ")
            fields.append(#""discContents": [\#(list)]"#)
        }
        if let hdr { fields.append(#""hdr": \#(hdr)"#) }
        if let packaging { fields.append(#""packaging": \#(packaging)"#) }
        if matched {
            fields.append(#""title": { "tmdbId": "1", "kind": "movie", "name": "Test" }"#)
            fields.append(#""unmatchedTitle": false"#)
        } else {
            fields.append(#""unmatchedTitle": true"#)
        }
        return try Fixtures.decode("{ \(fields.joined(separator: ", ")) }")
    }
}

// MARK: - Parameterized cases

nonisolated struct HDRCase: Sendable, CustomTestStringConvertible {
    let json: String?
    let expected: String
    var testDescription: String { "\(json ?? "absent") → \(expected)" }
}

nonisolated struct DetailsCase: Sendable, CustomTestStringConvertible {
    let name: String
    let hdr: String?
    let packaging: String?
    let missing: Bool
    var testDescription: String { name }

    init(_ name: String, hdr: String?, packaging: String?, missing: Bool) {
        self.name = name
        self.hdr = hdr
        self.packaging = packaging
        self.missing = missing
    }
}
