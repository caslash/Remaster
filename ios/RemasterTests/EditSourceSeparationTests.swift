//
//  EditSourceSeparationTests.swift
//  RemasterTests
//
//  Edits are kept apart from the copy's source data (RMSTR-63 AC 6): the
//  user's edits live in Copy.editableFieldsData, the source in editionData and
//  ownedFormats, so code that changes the source can't overwrite them. Today
//  two things change a saved copy's source:
//  - a rescan that adds a format (LibraryService.addFormatsToExistingCopy)
//    adds to ownedFormats;
//  - matching an unmatched copy to a title (LibraryService.updateTitle)
//    rewrites editionData with the picked title.
//  Each test edits a copy through EditCopyViewModel, then changes its source
//  and checks the stored edits are byte for byte the same and still win.
//
//  Amended 2026-12-13: a rescan of the same barcode onto a copy whose formats
//  were edited adds the new formats to the edit as well as to the source, and
//  "new" means not already shown (the effective formats). A different barcode
//  of the same title saves another copy and leaves the edited one alone.
//
//  The store is in memory; LibraryService is the real one. Each test gets its
//  own Container.shared (FactoryTesting's .container trait).
//

import FactoryKit
import FactoryTesting
import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("Edits are kept apart from source data", .container)
final class EditSourceSeparationTests {
    private let container: ModelContainer
    private let service: LibraryService
    private let posters = RecordingPosterStore()

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Copy.self, configurations: configuration)
        self.container = container

        let posters = self.posters
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        let service = LibraryService()
        Container.shared.libraryService.register { service }
        self.service = service
    }

    @Test("A rescan that adds a format keeps the HDR and packaging I filled in")
    func rescanKeepsEdits() async throws {
        let owned = try scannedCopy(upc: "786936900001", title: grinch)
        try seed(owned)
        try edit(owned) { viewModel in
            viewModel.hdrFormats = [.dolbyvision]
            viewModel.packaging = Packaging(steelbook: true)
        }
        let editsBefore = try #require(owned.editableFieldsData)

        let rescan = try scannedCopy(upc: "786936900001", title: grinch)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        // A separate context only sees what was actually saved.
        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.editableFieldsData == editsBefore, "The rescan changed the stored edits")
        #expect(Set(saved.ownedFormats ?? []) == ["4K UHD", "Blu-ray"], "The rescan didn't update the source formats")
        #expect(saved.effectiveHDRFormats == [.dolbyvision])
        #expect(saved.effectivePackaging?.getText() == "Steelbook")
        #expect(saved.getEdition()?.hdr == nil, "The edit leaked into the scan's own HDR")
        #expect(saved.getEdition()?.packaging?.getText() == "Unknown", "The edit leaked into the scan's own packaging")
    }

    @Test("Matching an unmatched copy to a title keeps the HDR and packaging I filled in")
    func rematchKeepsEdits() throws {
        let disc = try scannedCopy(upc: "0191329282809", title: nil)
        try seed(disc)
        try edit(disc) { viewModel in
            viewModel.hdrFormats = [.hdr10]
            viewModel.packaging = Packaging(steelbook: false, slipcover: false, memorabilia: false)
        }
        let editsBefore = try #require(disc.editableFieldsData)

        try service.updateTitle(disc, title: grinch)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.getEdition()?.title?.tmdbId == "8871", "The match didn't rewrite the edition's title")
        #expect(saved.editableFieldsData == editsBefore, "The match changed the stored edits")
        #expect(saved.effectiveHDRFormats == [.hdr10])
        #expect(saved.effectivePackaging?.getText() == "Standard case")
        #expect(saved.wasHDRFormatsEdited)
        #expect(saved.wasPackagingEdited)
    }

    // MARK: - A rescan onto edited formats (amended 2026-12-13)

    @Test("A rescan of the same barcode adds the new format to my formats edit and to the source")
    func rescanAddsToTheFormatsEdit() async throws {
        let owned = try scannedCopy(upc: "786936900001", title: grinch)
        owned.ownedFormats = [DiscFormat.uhd.rawValue]
        try seed(owned)
        try edit(owned) { viewModel in
            viewModel.formats = [.uhd, .dvd]
            viewModel.packaging = Packaging(steelbook: true)
        }

        let rescan = try scannedCopy(upc: "786936900001", title: grinch)
        rescan.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.effectiveFormats == [.uhd, .bluray, .dvd], "The rescanned format isn't shown, or the edit lost a format")
        #expect(saved.wasFormatsEdited, "The formats edit was dropped")
        #expect(saved.ownedFormats == [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue], "The source didn't gain the rescanned format")
        #expect(saved.effectivePackaging?.getText() == "Steelbook", "The rescan dropped the packaging edit")
    }

    @Test("A format my edit removed comes back on a rescan, without being stored twice")
    func rescanBringsBackARemovedFormat() async throws {
        let owned = try scannedCopy(upc: "786936900001", title: grinch)
        owned.ownedFormats = [DiscFormat.uhd.rawValue, DiscFormat.dvd.rawValue]
        try seed(owned)
        try edit(owned) { viewModel in
            viewModel.formats = [.uhd]
        }

        let rescan = try scannedCopy(upc: "786936900001", title: grinch)
        rescan.ownedFormats = [DiscFormat.dvd.rawValue]
        _ = try await service.addFormatsToExistingCopy(rescan)

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
        #expect(saved.effectiveFormats == [.uhd, .dvd])
        #expect(saved.ownedFormats == [DiscFormat.uhd.rawValue, DiscFormat.dvd.rawValue], "A format is stored twice in the source")
    }

    @Test("A format my edit already added isn't new on a rescan")
    func rescanOfAnEditedInFormatIsADuplicate() async throws {
        let owned = try scannedCopy(upc: "786936900001", title: grinch)
        try seed(owned)
        try edit(owned) { viewModel in
            viewModel.formats = [.uhd, .bluray]
        }
        let editsBefore = try #require(owned.editableFieldsData)

        let rescan = try scannedCopy(upc: "786936900001", title: grinch)
        rescan.ownedFormats = [DiscFormat.bluray.rawValue]

        await #expect(throws: LibraryError.duplicate) {
            try await self.service.addToLibrary(rescan)
        }
        #expect(owned.editableFieldsData == editsBefore)
    }

    @Test("A different barcode of the same title is another copy, and the edited copy is left alone")
    func differentBarcodeIsAnotherCopy() async throws {
        let owned = try scannedCopy(upc: "786936900001", title: grinch)
        try seed(owned)
        try edit(owned) { viewModel in
            viewModel.formats = [.uhd, .dvd]
        }
        let editsBefore = try #require(owned.editableFieldsData)

        let other = try scannedCopy(upc: "786936900002", title: grinch)
        other.ownedFormats = [DiscFormat.bluray.rawValue]
        try await service.addToLibrary(other, forceDuplicate: true)

        let copies = try ModelContext(container).fetch(FetchDescriptor<Copy>())
        #expect(copies.count == 2, "The other barcode didn't save as another copy")
        let saved = try #require(copies.first { $0.upc == "786936900001" })
        #expect(saved.editableFieldsData == editsBefore, "Saving another copy changed the edited one")
        #expect(saved.effectiveFormats == [.uhd, .dvd])
    }

    // MARK: - Helpers

    private let grinch = TMDBTitle(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas")

    private func seed(_ copy: Copy) throws {
        container.mainContext.insert(copy)
        try container.mainContext.save()
    }

    /// Opens the copy's sheet, applies `change` and saves, as the user would.
    private func edit(_ copy: Copy, _ change: (EditCopyViewModel) -> Void) throws {
        let viewModel = EditCopyViewModel(copy)
        change(viewModel)
        var successes = 0
        viewModel.saveCopy { successes += 1 }
        #expect(successes == 1, "The edit wasn't saved")
        #expect(viewModel.error == nil)
    }

    /// A scanned 4K copy with unknown HDR and unknown packaging, matched to
    /// `title`, or unmatched when it's nil.
    private func scannedCopy(upc: String, title: TMDBTitle?) throws -> Copy {
        var fields: [String] = [
            #""id": "\#(upc)""#,
            #""barcodes": { "upc": "\#(upc)" }"#,
            #""upcTitle": "Retail \#(upc)""#,
            #""format": "4K UHD""#,
            #""editionFlags": {}"#,
            #""packaging": {}"#,
            #""unmatchedTitle": \#(title == nil)"#,
        ]
        if let title {
            fields.append(#""title": { "tmdbId": "\#(title.tmdbId)", "kind": "\#(title.kind.rawValue)", "name": "\#(title.name)" }"#)
        }
        let edition = try Fixtures.decode("{ \(fields.joined(separator: ", ")) }")
        return Copy(upc: upc, ean: nil, kind: title?.kind.rawValue, tmdbId: title?.tmdbId,
                    ownedFormats: [DiscFormat.uhd.rawValue], edition: edition)
    }
}
