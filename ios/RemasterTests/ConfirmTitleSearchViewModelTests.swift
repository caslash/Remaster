//
//  ConfirmTitleSearchViewModelTests.swift
//  RemasterTests
//
//  The "Your Copy" screen after picking a title search result (RMSTR-17): the
//  formats start empty (so Add to Library starts disabled), a save stores the
//  title and the picked formats with no barcode, and a duplicate is reported
//  for the dialog instead of saving. A TV title can also note which seasons
//  are in the case (AC 4): free text, or Complete series. Reached from a
//  barcode that wasn't found (RMSTR-48), the save keeps that barcode.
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
import Vision
@testable import Remaster

@MainActor
@Suite("ConfirmTitleSearchViewModel", .container)
struct ConfirmTitleSearchViewModelTests {
    private let container: ModelContainer

    private let hoppers = Title(tmdbId: "1061474", kind: .movie, name: "Hoppers", year: 2026)
    private let wandaVision = Title(tmdbId: "85271", kind: .tv, name: "WandaVision", year: 2021)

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
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)

        #expect(viewModel.ownedFormats.isEmpty)
        #expect(!viewModel.isSaving)
    }

    @Test("Saving stores the title and every picked format, with no barcode")
    func savesTitleAndFormats() async throws {
        let viewModel = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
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
        let first = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        first.ownedFormats = [.bluray]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedItem != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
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
        let first = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        first.ownedFormats = [.dvd]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedItem != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        second.ownedFormats = [.uhd]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        #expect(second.libraryError == .ownedInOtherFormats(formats: ["DVD"]))
        #expect(second.savedItem == nil)
    }

    @Test("Add Another Copy saves despite the duplicate")
    func retrySavesAnotherCopy() async throws {
        let first = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        first.ownedFormats = [.bluray]
        first.saveToLibrary()
        await waitUntil("the first save to finish") { first.savedItem != nil }

        let second = ConfirmTitleSearchViewModel(title: hoppers, barcode: nil, shape: nil)
        second.ownedFormats = [.bluray]
        second.saveToLibrary()
        await waitUntil("the duplicate to be reported") { second.isDuplicate }

        second.saveToLibrary(isRetry: true)
        await waitUntil("the retry to save") { second.savedItem != nil }

        #expect(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).count == 2)
    }
    // MARK: - Season note (AC 4)

    @Test("A TV title's season note is saved with the copy, trimmed")
    func seasonNoteIsSavedTrimmed() async throws {
        let saved = try await save(wandaVision) { viewModel in
            viewModel.seasonNote = "  Season 2 \n"
        }

        #expect(saved.seasonNote == "Season 2")
    }

    @Test("A season note that's empty or only spaces saves as no note", arguments: ["", "   ", "\n\t "])
    func blankSeasonNoteIsNil(_ note: String) async throws {
        let saved = try await save(wandaVision) { viewModel in
            viewModel.seasonNote = note
        }

        #expect(saved.seasonNote == nil)
    }

    @Test("Complete series saves as the note")
    func completeSeriesIsSaved() async throws {
        let saved = try await save(wandaVision) { viewModel in
            viewModel.completeSeries = true
        }

        #expect(saved.seasonNote == "Complete Series")
    }

    @Test("Complete series wins over seasons typed before it was turned on")
    func completeSeriesReplacesHiddenText() async throws {
        let saved = try await save(wandaVision) { viewModel in
            // The field is hidden once Complete series is on, but its text stays.
            viewModel.seasonNote = "Season 2"
            viewModel.completeSeries = true
        }

        #expect(saved.seasonNote == "Complete Series")
    }

    @Test("Turning Complete series back off saves the seasons typed")
    func completeSeriesOffKeepsText() async throws {
        let saved = try await save(wandaVision) { viewModel in
            viewModel.seasonNote = "Seasons 1-3"
            viewModel.completeSeries = true
            viewModel.completeSeries = false
        }

        #expect(saved.seasonNote == "Seasons 1-3")
    }

    @Test("A movie never saves a season note, whatever the season fields hold")
    func movieSavesNoSeasonNote() async throws {
        let saved = try await save(hoppers) { viewModel in
            viewModel.seasonNote = "Season 2"
            viewModel.completeSeries = true
        }

        #expect(saved.seasonNote == nil, "A movie was saved with the season note \(saved.seasonNote ?? "")")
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
    private func save(_ title: Title, barcode: String? = nil, shape: VNBarcodeSymbology? = nil, configure: (ConfirmTitleSearchViewModel) -> Void = { _ in }) async throws -> LibraryItem {
        let viewModel = ConfirmTitleSearchViewModel(title: title, barcode: barcode, shape: shape)
        viewModel.ownedFormats = [.bluray]
        configure(viewModel)

        viewModel.saveToLibrary()
        await waitUntil("the save to finish") { viewModel.savedItem != nil || viewModel.error != nil || viewModel.isDuplicate }
        #expect(viewModel.error == nil)
        #expect(viewModel.libraryError == nil)

        return try #require(try ModelContext(container).fetch(FetchDescriptor<LibraryItem>()).first)
    }
}
