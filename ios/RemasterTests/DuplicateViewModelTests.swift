//
//  DuplicateViewModelTests.swift
//  RemasterTests
//
//  The "Already in your library" page (RMSTR-73 AC 2 and 3): the copies saved
//  with the scanned barcode, newest first, and the details it shows, which
//  come from the newest copy.
//
//  The view model resolves LibraryManaging and PosterStore from Container.shared
//  when it's created, so each test registers a real LibraryService on a fresh
//  in-memory container, and a stand-in poster store, first.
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
@Suite("DuplicateViewModel", .container)
final class DuplicateViewModelTests {
    private let container: ModelContainer

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: LibraryItem.self, configurations: configuration)
        self.container = container

        let posters = RecordingPosterStore()
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        let service = LibraryService()
        Container.shared.libraryService.register { service }
    }

    @Test("One copy with the barcode is counted once")
    func oneCopy() throws {
        try seed(copy(upc: "786936900001", formats: [.uhd], daysAgo: 1))

        let viewModel = DuplicateViewModel(barcode: "786936900001")

        #expect(viewModel.copies.count == 1)
    }

    @Test("Every copy with the barcode is counted, matched by UPC or EAN")
    func copiesByUPCOrEAN() throws {
        try seed(copy(upc: "786936900001", formats: [.uhd], daysAgo: 3))
        try seed(copy(upc: nil, ean: "786936900001", formats: [.uhd], daysAgo: 2))
        try seed(copy(upc: "999999999999", formats: [.dvd], daysAgo: 1))

        let viewModel = DuplicateViewModel(barcode: "786936900001")

        #expect(viewModel.copies.count == 2)
    }

    @Test("Copies come newest first, and the page's details are the newest copy's")
    func detailsFromNewestCopy() throws {
        try seed(copy(upc: "786936900001", formats: [.dvd], daysAgo: 10))
        let newest = try copy(upc: "786936900001", formats: [.uhd, .bluray], daysAgo: 1)
        try seed(newest)

        let viewModel = DuplicateViewModel(barcode: "786936900001")

        #expect(viewModel.copies.first?.dateAdded == newest.dateAdded)
        #expect(viewModel.ownedFormats == [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue])
        #expect(viewModel.dateAdded == newest.dateAdded)
    }

    @Test("The saved edition is the newest copy's snapshot")
    func editionFromNewestCopy() throws {
        try seed(copy(upc: "786936900001", formats: [.uhd], daysAgo: 1))

        let viewModel = DuplicateViewModel(barcode: "786936900001")

        let edition = try #require(viewModel.edition)
        let saved = try Fixtures.decode(Fixtures.comboPack)
        #expect(edition.id == saved.id)
        #expect(edition.upcTitle == saved.upcTitle)
        #expect(edition.title == saved.title)
    }

    @Test("No barcode finds no copies and shows no details")
    func noBarcode() throws {
        try seed(copy(upc: "786936900001", formats: [.uhd], daysAgo: 1))

        let viewModel = DuplicateViewModel(barcode: nil)

        #expect(viewModel.copies.isEmpty)
        #expect(viewModel.edition == nil)
        #expect(viewModel.ownedFormats == nil)
        #expect(viewModel.dateAdded == nil)
    }

    // MARK: - Helpers

    private func seed(_ item: LibraryItem) throws {
        container.mainContext.insert(item)
        try container.mainContext.save()
    }

    private func copy(upc: String?, ean: String? = nil, formats: [DiscFormat], daysAgo: Double) throws -> LibraryItem {
        let edition = try Fixtures.decode(Fixtures.comboPack)
        return LibraryItem(
            upc: upc,
            ean: ean,
            kind: edition.title?.kind.rawValue,
            tmdbId: edition.title?.tmdbId,
            ownedFormats: formats.map(\.rawValue),
            edition: edition,
            dateAdded: Date.now.addingTimeInterval(-daysAgo * 86_400)
        )
    }
}
