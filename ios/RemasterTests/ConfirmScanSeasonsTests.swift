//
//  ConfirmScanSeasonsTests.swift
//  RemasterTests
//
//  The confirm sheet's seasons for a TV disc (RMSTR-79):
//  - AC 1: the seasons are pre-filled from the retail title.
//  - AC 2: the show's season count is fetched, and picks above it are dropped.
//  - AC 4: Add stays disabled until seasons or Complete series are chosen.
//  - Picking another title ("Not this title?") starts the seasons over.
//  - Saving stores the chosen seasons with the copy.
//
//  The season count comes from a stub TitleServicing registered on the test's
//  own Container.shared (FactoryTesting's .container trait). Run with the
//  Remaster scheme: under Remaster_Sim the simulated title service wins.
//

import FactoryKit
import FactoryTesting
import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("ConfirmScanViewModel seasons", .container)
struct ConfirmScanSeasonsTests {
    private let titles = TVDetailsTitleService()

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Copy.self, configurations: configuration)
        let posters = RecordingPosterStore()
        let titles = self.titles
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        Container.shared.titleService.register { titles }
        let service = LibraryService()
        Container.shared.libraryService.register { service }
    }

    // MARK: - Pre-filled from the retail title (AC 1)

    @Test("The seasons in the retail title are picked when the sheet opens")
    func prefillsFromRetailTitle() throws {
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("Rick and Morty: Seasons 1-3"))

        #expect(viewModel.seasonScope == .specific(seasons: [1, 2, 3]))
        #expect(viewModel.parsedSeasonScope == .specific(seasons: [1, 2, 3]))
        #expect(viewModel.seasonSelection == [1, 2, 3])
        #expect(!viewModel.isSeasonNotSelected)
    }

    @Test("A complete series retail title picks Complete series")
    func prefillsCompleteSeries() throws {
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("WandaVision: The Complete Series"))

        #expect(viewModel.seasonScope == .complete)
        #expect(!viewModel.isSeasonNotSelected)
    }

    // MARK: - Add needs seasons (AC 4)

    @Test("A retail title with no seasons leaves Add disabled until seasons are chosen")
    func noSeasonsDisablesAdd() throws {
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("Rick and Morty"))

        #expect(viewModel.seasonScope == nil)
        #expect(viewModel.isSeasonNotSelected)
        #expect(viewModel.isPrimaryButtonDisabled)

        viewModel.seasonScope = .specific(seasons: [])
        #expect(viewModel.isPrimaryButtonDisabled, "Add is enabled with Specific seasons but none picked")

        viewModel.seasonSelection = [2]
        #expect(!viewModel.isPrimaryButtonDisabled, "Add is disabled with a season picked")

        viewModel.seasonScope = .complete
        #expect(!viewModel.isPrimaryButtonDisabled, "Add is disabled with Complete series")
    }

    @Test("A movie never needs seasons")
    func movieNeedsNoSeasons() throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(upcTitle: "Shrek: Season 1", kind: "movie"))

        #expect(!viewModel.isTV)
        #expect(!viewModel.isSeasonNotSelected)
    }

    // MARK: - The season count (AC 2)

    @Test("The show's season count is loaded, and picks above it are dropped")
    func loadsCountAndDropsExtraPicks() async throws {
        titles.answer = TVDetails(tmdbId: "60625", kind: .tv, seasonCount: 8)
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("Rick and Morty: Seasons 7-9"))

        viewModel.loadNumberOfSeasons()
        #expect(viewModel.isLoadingSeasons)
        await waitUntil("the season count to load") { !viewModel.isLoadingSeasons }

        #expect(viewModel.numberOfSeasons == 8)
        #expect(viewModel.seasonSelection == [7, 8])
        #expect(titles.requested == ["60625"])
    }

    @Test("With no season count, the picks are kept and the count stays unknown")
    func noCountKeepsPicks() async throws {
        titles.answer = nil
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("Rick and Morty: Seasons 7-9"))

        viewModel.loadNumberOfSeasons()
        await waitUntil("the season count to load") { !viewModel.isLoadingSeasons }

        #expect(viewModel.numberOfSeasons == nil)
        #expect(viewModel.seasonSelection == [7, 8, 9])
    }

    @Test("A season count for another show is ignored")
    func otherShowsCountIgnored() async throws {
        titles.answer = TVDetails(tmdbId: "999", kind: .tv, seasonCount: 2)
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("Rick and Morty: Seasons 7-9"))

        viewModel.loadNumberOfSeasons()
        await waitUntil("the season count to load") { !viewModel.isLoadingSeasons }

        #expect(viewModel.numberOfSeasons == nil)
        #expect(viewModel.seasonSelection == [7, 8, 9])
    }

    @Test("A movie doesn't ask for a season count")
    func movieAsksForNoCount() async throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(upcTitle: "Shrek", kind: "movie"))

        viewModel.loadNumberOfSeasons()
        await settle()

        #expect(!viewModel.isLoadingSeasons)
        #expect(titles.requested.isEmpty)
    }

    // MARK: - Picking another title

    @Test("Picking another title clears the count and pre-fills from the retail title again")
    func pickingAnotherTitleStartsOver() async throws {
        titles.answer = TVDetails(tmdbId: "2316", kind: .tv, seasonCount: 9)
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("The Office: Seasons 1-3"))
        viewModel.seasonScope = .complete

        viewModel.updateEditionTitle(TMDBTitle(tmdbId: "2316", kind: .tv, name: "The Office"))

        #expect(viewModel.seasonScope == .specific(seasons: [1, 2, 3]))
        await waitUntil("the new show's season count") { viewModel.numberOfSeasons == 9 }
        #expect(titles.requested.last == "2316")
    }

    // MARK: - Saving

    @Test("The chosen seasons are saved with the copy")
    func savesSeasons() async throws {
        let viewModel = ConfirmScanViewModel(edition: try tvEdition("Rick and Morty: Season 7"))
        viewModel.seasonSelection = [7, 8]

        viewModel.saveToLibrary()
        await waitUntil("the copy to save") { viewModel.savedCopy != nil }

        #expect(viewModel.savedCopy?.getSeasonScope() == .specific(seasons: [7, 8]))
    }

    @Test("A movie is saved with no seasons")
    func movieSavesNoSeasons() async throws {
        let viewModel = ConfirmScanViewModel(edition: try edition(upcTitle: "Shrek: The Complete Series", kind: "movie"))

        viewModel.saveToLibrary()
        await waitUntil("the copy to save") { viewModel.savedCopy != nil }

        #expect(viewModel.savedCopy?.getSeasonScope() == nil)
    }

    // MARK: - Helpers

    private func tvEdition(_ upcTitle: String) throws -> Edition {
        try edition(upcTitle: upcTitle, kind: "tv")
    }

    private func edition(upcTitle: String, kind: String) throws -> Edition {
        try Fixtures.decode("""
        {
          "id": "883929815852",
          "upcTitle": "\(upcTitle)",
          "barcodes": { "upc": "883929815852" },
          "kind": "\(kind)",
          "format": "DVD",
          "packaging": {},
          "editionFlags": {},
          "title": { "tmdbId": "60625", "kind": "\(kind)", "name": "Rick and Morty" },
          "unmatchedTitle": false
        }
        """)
    }
}

/// Answers every season count request with `answer`, and records the IDs asked for.
nonisolated final class TVDetailsTitleService: TitleServicing, @unchecked Sendable {
    private let lock = NSLock()
    private var _answer: TVDetails?
    private var _requested: [String] = []

    var answer: TVDetails? {
        get { lock.withLock { _answer } }
        set { lock.withLock { _answer = newValue } }
    }

    var requested: [String] { lock.withLock { _requested } }

    func searchTitle(_ query: String) async throws(TitleSearchError) -> [TMDBTitle] { [] }

    func fetchTVDetails(_ tmdbId: String) async -> TVDetails? {
        lock.withLock {
            _requested.append(tmdbId)
            return _answer
        }
    }
}
