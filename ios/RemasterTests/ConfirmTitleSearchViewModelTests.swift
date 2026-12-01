//
//  ConfirmTitleSearchViewModelTests.swift
//  RemasterTests
//
//  The "Your Copy" screen after picking a title search result (RMSTR-17): the
//  formats start empty (so Add to Library starts disabled), a save stores the
//  title and the picked formats with no barcode, and a duplicate is reported
//  for the dialog instead of saving.
//
//  The duplicate rules themselves are tested in LibraryServiceTests; these
//  tests check the view model hands the service the right item and reports
//  what comes back.
//
//  Each test registers an in-memory container, a stand-in poster store and a
//  LibraryService built on them, so saving never touches the app's real store
//  or downloads a poster.
//

import FactoryKit
import FactoryTesting
import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("ConfirmTitleSearchViewModel", .container)
struct ConfirmTitleSearchViewModelTests {
    private let container: ModelContainer

    private let hoppers = Title(tmdbId: "1061474", kind: .movie, name: "Hoppers", year: 2026)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: LibraryItem.self, configurations: configuration)
        self.container = container
        let posters = RecordingPosterStore()
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        // libraryService is a singleton, so without this the view model could
        // get a LibraryService another test created against its own store.
        let service = LibraryService()
        Container.shared.libraryService.register { service }
    }

    @Test("No format is picked to start with, so there's nothing to save yet")
    func startsWithNoFormats() {
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers)

        #expect(viewModel.ownedFormats.isEmpty)
        #expect(!viewModel.isSaving)
    }

    @Test("Saving stores the title and every picked format, with no barcode")
    func savesTitleAndFormats() async throws {
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers)
        viewModel.ownedFormats = [.bluray, .uhd]

        viewModel.saveToLibrary()
        await waitUntil("the save to finish") { viewModel.savedItem != nil || viewModel.error != nil || viewModel.isDuplicate }
        #expect(viewModel.error == nil, "Saving failed: \(String(describing: viewModel.error))")
        #expect(viewModel.libraryError == nil, "Saving reported a duplicate: \(String(describing: viewModel.libraryError))")

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).first)
        #expect(saved.tmdbId == "1061474")
        #expect(saved.kind == "movie")
        #expect(saved.upc == nil)
        #expect(saved.ean == nil)
        #expect(saved.ownedFormats == ["4K UHD", "Blu-ray"], "A combo pack should save both formats, highest first")
        #expect(saved.displayTitle == "Hoppers")
        #expect(saved.year == 2026)
        #expect(saved.editionData == nil, "A title search add should save no edition, not a placeholder")
        #expect(saved.getEdition() == nil)
        #expect(!viewModel.isDuplicate)
        #expect(viewModel.error == nil)
    }

    @Test("A title already owned in a picked format is reported as a duplicate and not saved")
    func duplicateIsReported() async throws {
        let first = ConfirmTitleSearchViewModel(title: hoppers)
        first.ownedFormats = [.bluray]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedItem != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers)
        second.ownedFormats = [.bluray, .uhd]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        #expect(second.libraryError == .duplicate)
        #expect(second.savedItem == nil)
        #expect(!second.isSaving)
        #expect(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).count == 1)
    }

    @Test("A title owned only in other formats names them for the dialog")
    func otherFormatsAreReported() async throws {
        let first = ConfirmTitleSearchViewModel(title: hoppers)
        first.ownedFormats = [.dvd]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedItem != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers)
        second.ownedFormats = [.uhd]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        #expect(second.libraryError == .ownedInOtherFormats(formats: ["DVD"]))
        #expect(second.savedItem == nil)
    }

    @Test("Add Another Copy saves despite the duplicate")
    func retrySavesAnotherCopy() async throws {
        let first = ConfirmTitleSearchViewModel(title: hoppers)
        first.ownedFormats = [.bluray]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedItem != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers)
        second.ownedFormats = [.bluray]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        second.saveToLibrary(isRetry: true)
        await waitUntil("the retry to save") { second.savedItem != nil }

        #expect(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).count == 2)
    }
}
