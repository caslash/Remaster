//
//  EditCopyViewModelTests.swift
//  RemasterTests
//
//  The Edit Copy sheet's Delete This Copy (RMSTR-75 AC 11 and 12): the delete
//  goes through LibraryManaging for that copy only, the sheet is told to close
//  only when it worked, and a failure is reported instead of swallowed. What a
//  delete does to the title (kept, or removed with its last copy) is
//  LibraryService's, tested in LibraryServiceTests.
//
//  Saving an edit (RMSTR-63): the sheet starts from the copy's effective
//  values, and Save stores one edit per field the user changed from the
//  source (the scan's edition, or the formats picked at a title search add),
//  in the copy's editableFieldsData. A field edited to Unknown is still an
//  edit (its wrapper holds nil); a field left as the source has no wrapper;
//  nothing changed stores nothing. HDR is only edited on a copy with 4K UHD.
//  That the edit stays with its own copy across a relaunch is
//  EditPersistenceTests', against a real store.
//
//  EditCopyViewModel resolves LibraryManaging from Container.shared when it's
//  created, so each test registers a stand-in first. Each test gets its own
//  Container.shared (FactoryTesting's .container trait).
//

import FactoryKit
import FactoryTesting
import Foundation
import Testing
@testable import Remaster

@MainActor
@Suite("EditCopyViewModel", .container)
final class EditCopyViewModelTests {
    private let library = RecordingLibrary()

    init() {
        Container.shared.libraryService.register { [library] in library }
    }

    @Test("Delete This Copy deletes that copy, not its title, and then closes the sheet")
    func deleteGoesThroughTheService() {
        let copy = Copy(upc: "786936900001", ean: nil, kind: nil, tmdbId: nil, ownedFormats: nil, edition: nil)
        let viewModel = EditCopyViewModel(copy)
        var successes = 0

        viewModel.deleteCopy { successes += 1 }

        #expect(library.deletedCopies.count == 1)
        #expect(library.deletedCopies.first === copy, "A different copy was deleted")
        #expect(library.deletedTitles.isEmpty, "The sheet deleted the whole title")
        #expect(successes == 1)
        #expect(viewModel.error == nil)
    }

    @Test("A delete that fails is reported, and the sheet stays open")
    func failedDeleteIsReported() {
        library.deleteError = LibraryError.duplicateNotFound
        let viewModel = EditCopyViewModel(Copy(upc: "786936900001", ean: nil, kind: nil, tmdbId: nil, ownedFormats: nil, edition: nil))
        var successes = 0

        viewModel.deleteCopy { successes += 1 }

        #expect(successes == 0, "The sheet was told to close although nothing was deleted")
        #expect((viewModel.error as? LibraryError) == .duplicateNotFound)
    }

    // MARK: - Saving an edit (RMSTR-63)

    @Test("Saving without changing anything stores no edits, saves, and closes the sheet")
    func saveWithoutChangesStoresNothing() throws {
        let copy = try scannedCopy(formats: [.uhd], hdr: #"["HDR10"]"#, packaging: #"{ "steelbook": true }"#)
        let viewModel = EditCopyViewModel(copy)
        var successes = 0

        viewModel.saveCopy { successes += 1 }

        #expect(copy.editableFieldsData == nil, "An unchanged sheet stored an edit")
        #expect(library.saveCount == 1)
        #expect(successes == 1)
        #expect(viewModel.error == nil)
    }

    @Test("The sheet opens with the copy's values: its edits where it has them, the scan's otherwise")
    func sheetStartsFromEffectiveValues() throws {
        let copy = try scannedCopy(formats: [.uhd, .bluray], hdr: nil, packaging: #"{ "steelbook": true }"#)
        let first = EditCopyViewModel(copy)
        first.packaging = Packaging(steelbook: true, slipcover: true)
        first.saveCopy { }

        let reopened = EditCopyViewModel(copy)

        #expect(reopened.formats == [.uhd, .bluray])
        #expect(reopened.hdrFormats == nil, "Unknown HDR opened as something else")
        #expect(reopened.packaging == Packaging(steelbook: true, slipcover: true))
    }

    @Test("Changing only the packaging stores only a packaging edit")
    func packagingEditOnly() throws {
        let copy = try scannedCopy(formats: [.uhd], hdr: #"["HDR10"]"#, packaging: #"{ "steelbook": true }"#)
        let viewModel = EditCopyViewModel(copy)
        viewModel.packaging = Packaging(steelbook: true, slipcover: true)

        viewModel.saveCopy { }

        let edits = try #require(copy.getEditableFields())
        #expect(edits.formats == nil, "Formats were stored although they weren't changed")
        #expect(edits.hdrFormats == nil, "HDR was stored although it wasn't changed")
        #expect(edits.packaging?.userPackaging == Packaging(steelbook: true, slipcover: true))
        #expect(copy.effectivePackaging?.getText() == "Steelbook, Slipcover")
        #expect(copy.effectiveHDRFormats == [.hdr10], "The scan's HDR is lost after a packaging edit")
    }

    @Test("Choosing Unknown over a scanned value is kept as an edit to Unknown")
    func editToUnknownIsAnEdit() throws {
        let copy = try scannedCopy(formats: [.uhd], hdr: #"["HDR10"]"#, packaging: #"{ "steelbook": true }"#)
        let viewModel = EditCopyViewModel(copy)
        viewModel.packaging = nil
        viewModel.hdrFormats = nil

        viewModel.saveCopy { }

        let edits = try #require(copy.getEditableFields())
        let packaging = try #require(edits.packaging, "Unknown wasn't stored as an edit")
        #expect(packaging.userPackaging == nil)
        let hdr = try #require(edits.hdrFormats, "Unknown wasn't stored as an edit")
        #expect(hdr.userHDRFormats == nil)
        #expect(copy.wasPackagingEdited)
        #expect(copy.effectivePackaging == nil)
        #expect(copy.effectiveHDRFormats == nil)
    }

    @Test("Standard case and None (SDR) are stored as known values, not as Unknown")
    func standardCaseAndNoneAreValues() throws {
        let copy = try scannedCopy(formats: [.uhd], hdr: nil, packaging: "{}")
        let viewModel = EditCopyViewModel(copy)
        viewModel.packaging = Packaging(steelbook: false, slipcover: false, memorabilia: false)
        viewModel.hdrFormats = []

        viewModel.saveCopy { }

        #expect(copy.effectivePackaging?.getText() == "Standard case")
        #expect(copy.effectiveHDRFormats == [], "None (SDR) was stored as Unknown")
    }

    @Test("HDR picked on a 4K copy is stored")
    func hdrEditOnUHD() throws {
        let copy = try scannedCopy(formats: [.uhd], hdr: nil, packaging: "{}")
        let viewModel = EditCopyViewModel(copy)
        viewModel.hdrFormats = [.dolbyvision, .hdr10]

        viewModel.saveCopy { }

        #expect(Set(copy.effectiveHDRFormats ?? []) == [.dolbyvision, .hdr10])
        #expect(copy.getEditableFields()?.packaging == nil)
    }

    @Test("HDR isn't stored for a copy without 4K UHD, where the sheet doesn't show it")
    func noHDREditWithoutUHD() throws {
        let copy = try scannedCopy(formats: [.bluray], hdr: nil, packaging: "{}")
        let viewModel = EditCopyViewModel(copy)
        viewModel.hdrFormats = [.hdr10]

        viewModel.saveCopy { }

        #expect(copy.getEditableFields()?.hdrFormats == nil)
    }

    @Test("Edited formats are stored highest first, and the copy's source formats are left as they were")
    func formatsEdit() throws {
        let copy = try scannedCopy(formats: [.dvd], hdr: nil, packaging: "{}")
        let viewModel = EditCopyViewModel(copy)
        viewModel.formats = [.dvd, .uhd]

        viewModel.saveCopy { }

        #expect(copy.effectiveFormats == [.uhd, .dvd])
        #expect(copy.ownedFormats == [DiscFormat.dvd.rawValue], "The edit overwrote the copy's own formats")
    }

    @Test("Saving an edited copy again without changes keeps its edits")
    func resaveKeepsEdits() throws {
        let copy = try scannedCopy(formats: [.uhd], hdr: #"["HDR10"]"#, packaging: #"{ "steelbook": true }"#)
        let first = EditCopyViewModel(copy)
        first.packaging = nil
        first.saveCopy { }

        EditCopyViewModel(copy).saveCopy { }

        #expect(copy.wasPackagingEdited, "Saving again dropped the edit to Unknown")
        #expect(copy.effectivePackaging == nil)
    }

    @Test("A copy added by title search, with no edition, can be filled in the same way")
    func titleSearchCopyCanBeFilledIn() throws {
        let copy = Copy(title: TMDBTitle(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas"),
                        ownedFormats: [DiscFormat.uhd.rawValue])
        let viewModel = EditCopyViewModel(copy)
        #expect(viewModel.hdrFormats == nil)
        #expect(viewModel.packaging == nil)
        viewModel.hdrFormats = [.hdr10]
        viewModel.packaging = Packaging(steelbook: true)

        viewModel.saveCopy { }

        #expect(copy.effectiveHDRFormats == [.hdr10])
        #expect(copy.effectivePackaging?.getText() == "Steelbook")
        #expect(copy.getEditableFields()?.formats == nil, "Formats were stored although they weren't changed")
    }

    @Test("A save that fails is reported, and the sheet stays open")
    func failedSaveIsReported() throws {
        library.saveError = LibraryError.duplicateNotFound
        let copy = try scannedCopy(formats: [.uhd], hdr: nil, packaging: "{}")
        let viewModel = EditCopyViewModel(copy)
        viewModel.packaging = Packaging(steelbook: true)
        var successes = 0

        viewModel.saveCopy { successes += 1 }

        #expect(successes == 0, "The sheet was told to close although nothing was saved")
        #expect((viewModel.error as? LibraryError) == .duplicateNotFound)
    }

    // MARK: - Helpers

    /// A scanned copy whose edition has the given HDR and packaging. A `nil`
    /// leaves the key out, which the schema reads as unknown.
    private func scannedCopy(formats: [DiscFormat], hdr: String?, packaging: String?) throws -> Copy {
        var fields: [String] = [
            #""id": "0786936900001""#,
            #""barcodes": { "upc": "786936900001" }"#,
            #""upcTitle": "Test Edition""#,
            #""editionFlags": {}"#,
            #""unmatchedTitle": true"#,
        ]
        if let hdr { fields.append(#""hdr": \#(hdr)"#) }
        if let packaging { fields.append(#""packaging": \#(packaging)"#) }
        let edition = try Fixtures.decode("{ \(fields.joined(separator: ", ")) }")
        return Copy(upc: "786936900001", ean: nil, kind: nil, tmdbId: nil,
                    ownedFormats: formats.map(\.rawValue), edition: edition)
    }
}
