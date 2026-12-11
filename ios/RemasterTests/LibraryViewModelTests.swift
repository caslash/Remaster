//
//  LibraryViewModelTests.swift
//  RemasterTests
//
//  Deleting from a library card's context menu (RMSTR-18 AC 6; RMSTR-75: the
//  grid lists titles, so the menu deletes the whole title with its copies): the
//  delete goes through LibraryManaging, and a failure is reported instead of
//  swallowed.
//
//  LibraryViewModel resolves LibraryManaging from Container.shared when it's
//  created, so each test registers a stand-in first. Each test gets its own
//  Container.shared (FactoryTesting's .container trait).
//

import FactoryKit
import FactoryTesting
import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("LibraryViewModel", .container)
final class LibraryViewModelTests {
    private let library = RecordingLibrary()

    init() {
        Container.shared.libraryService.register { [library] in library }
    }

    @Test("Deleting from the card menu deletes that title through the library service")
    func deleteGoesThroughTheService() {
        let title = Title(displayTitle: "Hoppers")
        let viewModel = LibraryViewModel()

        viewModel.deleteTitle(title)

        #expect(library.deletedTitles.count == 1)
        #expect(library.deletedTitles.first === title, "A different title was deleted")
        #expect(library.deletedCopies.isEmpty, "The card menu deleted a copy instead of the title")
        #expect(viewModel.error == nil)
    }

    @Test("A delete that fails is reported, not swallowed")
    func failedDeleteIsReported() {
        library.deleteError = LibraryError.duplicateNotFound
        let viewModel = LibraryViewModel()

        viewModel.deleteTitle(Title(displayTitle: "Hoppers"))

        #expect(viewModel.error != nil, "The failed delete wasn't reported")
        #expect((viewModel.error as? LibraryError) == .duplicateNotFound)
    }

    @Test("A successful delete after a failed one doesn't leave the old error showing")
    func successAfterFailure() {
        let title = Title(displayTitle: "Hoppers")
        let viewModel = LibraryViewModel()
        library.deleteError = LibraryError.duplicateNotFound
        viewModel.deleteTitle(title)
        viewModel.error = nil   // the alert's OK clears its binding

        library.deleteError = nil
        viewModel.deleteTitle(title)

        #expect(viewModel.error == nil)
    }
}

/// A LibraryManaging that records deletes (of copies and of titles) and saves,
/// and can be told to fail them. The other requirements aren't used by the view
/// models that delete or save (LibraryViewModel, EditCopyViewModel).
final class RecordingLibrary: LibraryManaging {
    var deletedCopies: [Copy] = []
    var deletedTitles: [Title] = []
    var deleteError: Error?
    var saveCount = 0
    var saveError: Error?

    func deleteFromLibrary(_ item: Copy) throws {
        if let deleteError { throw deleteError }
        deletedCopies.append(item)
    }

    func deleteFromLibrary(_ title: Title) throws {
        if let deleteError { throw deleteError }
        deletedTitles.append(title)
    }

    func save() throws {
        if let saveError { throw saveError }
        saveCount += 1
    }

    nonisolated func addToLibrary(_ item: Copy, forceDuplicate: Bool) async throws { }
    func updateTitle(_ item: Copy, title: TMDBTitle) throws { }
    func findCopiesWithBarcode(_ barcode: String?) throws -> [Copy]? { nil }
    func findAmountOfCopiesWithBarcode(upc: String?, ean: String?) throws -> Int { 0 }
    func findCopiesByTitle(kind: String?, tmdbId: String?) throws -> [Copy]? { nil }
    func findTitle(kind: Kind.RawValue?, tmdbId: String?) throws -> Title? { nil }
    nonisolated func addFormatsToExistingCopy(_ item: Copy) async throws -> Copy { item }
}
