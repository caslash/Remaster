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
}
