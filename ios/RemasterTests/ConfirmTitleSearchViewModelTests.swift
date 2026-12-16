//
//  ConfirmTitleSearchViewModelTests.swift
//  RemasterTests
//
//  The "Your Copy" screen after picking a title search result (RMSTR-17): the
//  formats start empty (so Add to Library starts disabled), a save stores the
//  title and the picked formats with no barcode, and a duplicate is reported
//  for the dialog instead of saving. A TV title also needs the seasons in the
//  case, or Complete series, before it can be added (RMSTR-79). Reached from
//  a barcode that wasn't found (RMSTR-48), the save keeps that barcode.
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
import OrderedCollections
import SwiftData
import Testing
import Vision
@testable import Remaster

@MainActor
@Suite("ConfirmTitleSearchViewModel", .container)
struct ConfirmTitleSearchViewModelTests {
    private let container: ModelContainer

    private let hoppers = TMDBTitle(tmdbId: "1061474", kind: .movie, name: "Hoppers", year: 2026)
    private let wandaVision = TMDBTitle(tmdbId: "85271", kind: .tv, name: "WandaVision", year: 2021)

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Copy.self, configurations: configuration)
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
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)

        #expect(viewModel.ownedFormats.isEmpty)
        #expect(!viewModel.isSaving)
    }

    @Test("Saving stores the title and every picked format, with no barcode")
    func savesTitleAndFormats() async throws {
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        viewModel.ownedFormats = [.bluray, .uhd]

        viewModel.saveToLibrary()
        await waitUntil("the save to finish") { viewModel.savedCopy != nil || viewModel.error != nil || viewModel.isDuplicate }
        #expect(viewModel.error == nil, "Saving failed: \(String(describing: viewModel.error))")
        #expect(viewModel.libraryError == nil, "Saving reported a duplicate: \(String(describing: viewModel.libraryError))")

        let saved = try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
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
        let first = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        first.ownedFormats = [.bluray]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedCopy != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        second.ownedFormats = [.bluray, .uhd]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        #expect(second.libraryError == .duplicate)
        #expect(second.savedCopy == nil)
        #expect(!second.isSaving)
        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 1)
    }

    @Test("A title owned only in other formats names them for the dialog")
    func otherFormatsAreReported() async throws {
        let first = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        first.ownedFormats = [.dvd]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedCopy != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        second.ownedFormats = [.uhd]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        #expect(second.libraryError == .ownedInOtherFormats(formats: ["DVD"]))
        #expect(second.savedCopy == nil)
    }

    @Test("Add Another Copy saves despite the duplicate")
    func retrySavesAnotherCopy() async throws {
        let first = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        first.ownedFormats = [.bluray]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedCopy != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        second.ownedFormats = [.bluray]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        second.saveToLibrary(isRetry: true)
        await waitUntil("the retry to save") { second.savedCopy != nil }

        #expect(try ModelContext(container).fetch(FetchDescriptor<Copy>()).count == 2)
    }

    // MARK: - Seasons (RMSTR-79)

    @Test("The seasons picked are saved with the copy")
    func pickedSeasonsAreSaved() async throws {
        let saved = try await save(wandaVision) { viewModel in
            viewModel.seasonScope = .specific(seasons: [])
            viewModel.seasonSelection = [1, 3]
        }

        #expect(saved.getSeasonScope() == .specific(seasons: [1, 3]))
        #expect(saved.seasonNote == nil)
    }

    @Test("Complete series is saved without needing the season count")
    func completeSeriesIsSaved() async throws {
        let saved = try await save(wandaVision) { viewModel in
            viewModel.seasonScope = .complete
        }

        #expect(saved.getSeasonScope() == .complete)
    }

    @Test("A movie never saves seasons, whatever the season choice holds")
    func movieSavesNoSeasons() async throws {
        let saved = try await save(hoppers) { viewModel in
            viewModel.seasonScope = .complete
        }

        #expect(saved.getSeasonScope() == nil)
    }

    @Test("A TV show can't be added until seasons or Complete series are chosen")
    func tvNeedsSeasons() {
        let viewModel = ConfirmTitleSearchViewModel(title: wandaVision, barcode: nil, shape: nil)
        viewModel.ownedFormats = [.bluray]
        #expect(viewModel.isAddDisabled, "Add is enabled with nothing chosen")

        viewModel.seasonScope = .specific(seasons: [])
        #expect(viewModel.isAddDisabled, "Add is enabled with Specific seasons but none picked")

        viewModel.seasonSelection = [1]
        #expect(!viewModel.isAddDisabled, "Add is disabled with a season picked")

        viewModel.seasonScope = .complete
        #expect(!viewModel.isAddDisabled, "Add is disabled with Complete series and no season count")

        viewModel.ownedFormats = []
        #expect(viewModel.isAddDisabled, "Add is enabled with no format")
    }

    @Test("A movie needs only a format")
    func movieNeedsNoSeasons() {
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        #expect(viewModel.isAddDisabled)

        viewModel.ownedFormats = [.bluray]
        #expect(!viewModel.isAddDisabled)
    }

    // MARK: - A barcode that wasn't found (RMSTR-48)

    @Test("With no barcode there's nothing to show in the footer")
    func noBarcodeByDefault() {
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)

        #expect(viewModel.barcode == nil)
    }

    @Test("A typed 12-digit UPC that wasn't found is saved with the copy as its UPC")
    func typedUPCIsSaved() async throws {
        let saved = try await save(hoppers, barcode: "043396648654")

        #expect(saved.upc == "043396648654")
        #expect(saved.ean == nil)
        #expect(saved.tmdbId == "1061474", "The picked title wasn't saved with the barcode")
        #expect(saved.editionData == nil, "A barcode with no lookup result should save no edition")
    }

    @Test("A scanned EAN-13 that wasn't found is saved with the copy as its EAN")
    func scannedEANIsSaved() async throws {
        let saved = try await save(hoppers, barcode: "0043396648654", shape: .ean13)

        #expect(saved.ean == "0043396648654")
        #expect(saved.upc == nil)
    }

    @Test("The barcode is shown to the view so the footer can name it")
    func barcodeIsExposed() {
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers, barcode: "404", shape: nil)

        #expect(viewModel.barcode == "404")
    }

    // MARK: - Helpers

    /// Picks Blu-ray, applies `configure`, saves with the given barcode, and
    /// returns the copy as stored.
    private func save(_ title: TMDBTitle, barcode: String? = nil, shape: VNBarcodeSymbology? = nil, configure: (ConfirmTitleSearchViewModel) -> Void = { _ in }) async throws -> Copy {
        let viewModel = ConfirmTitleSearchViewModel(title: title, barcode: barcode, shape: shape)
        viewModel.ownedFormats = [.bluray]
        configure(viewModel)

        viewModel.saveToLibrary()
        await waitUntil("the save to finish") { viewModel.savedCopy != nil || viewModel.error != nil || viewModel.isDuplicate }
        #expect(viewModel.error == nil)
        #expect(viewModel.libraryError == nil)

        return try #require(try ModelContext(container).fetch(FetchDescriptor<Copy>()).first)
    }
}
