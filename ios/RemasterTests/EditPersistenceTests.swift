//
//  EditPersistenceTests.swift
//  RemasterTests
//
//  An edit is kept on the device, with that copy only (RMSTR-63 AC 3): a copy
//  edited from its sheet keeps the edit after the app is relaunched, and the
//  title's other copies are left as they were.
//
//  The store is on disk in a temporary folder and opened the way the app opens
//  it (App+Injection.swift): schema V3 through AppMigrationPlan. The edit goes
//  through EditCopyViewModel and the real LibraryService. The "relaunch"
//  releases everything that held that container (Container.shared is reset)
//  and opens the store again in a new container, which only sees what reached
//  the disk.
//
//  Each test gets its own Container.shared (FactoryTesting's .container trait).
//

import FactoryKit
import FactoryTesting
import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("Edits survive a relaunch", .container, .serialized)
final class EditPersistenceTests {
    private let folder: URL
    private var storeURL: URL { folder.appending(path: "Library.store") }

    private static let editedUPC = "786936900001"
    private static let otherUPC = "786936900002"

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "EditPersistenceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("An edit is still there after a relaunch, on that copy only")
    func editSurvivesRelaunch() throws {
        try launchAndEdit { viewModel in
            viewModel.hdrFormats = [.dolbyvision]
            viewModel.packaging = Packaging(steelbook: true, slipcover: true)
        }

        let context = try relaunch()

        let edited = try copy(upc: Self.editedUPC, in: context)
        #expect(edited.effectiveHDRFormats == [.dolbyvision])
        #expect(edited.effectivePackaging?.getText() == "Steelbook, Slipcover")
        #expect(edited.wasHDRFormatsEdited)
        #expect(edited.wasPackagingEdited)
        #expect(!edited.wasFormatsEdited, "Formats were stored although they weren't changed")

        let other = try copy(upc: Self.otherUPC, in: context)
        #expect(other.editableFieldsData == nil, "The edit reached the title's other copy")
        #expect(other.effectiveHDRFormats == nil)
        #expect(other.effectivePackaging?.getText() == "Standard case")

        let title = try #require(edited.title)
        #expect(title.copies.count == 2, "The title lost or gained a copy")
    }

    @Test("An edit to Unknown is still an edit to Unknown after a relaunch")
    func editToUnknownSurvivesRelaunch() throws {
        try launchAndEdit { viewModel in
            viewModel.packaging = nil
        }

        let context = try relaunch()

        let edited = try copy(upc: Self.editedUPC, in: context)
        #expect(edited.wasPackagingEdited, "The edit to Unknown was lost")
        #expect(edited.effectivePackaging == nil)
        #expect(edited.getEdition()?.packaging?.getText() == "Steelbook", "The scan's own packaging changed")
    }

    @Test("After a relaunch, the sheet opens with the edited values")
    func sheetReopensWithEdits() throws {
        try launchAndEdit { viewModel in
            viewModel.hdrFormats = [.hdr10]
            viewModel.packaging = Packaging(steelbook: false, slipcover: false, memorabilia: false)
        }

        let context = try relaunch()
        // The sheet only needs a library to exist; this one records instead of saving.
        let library = RecordingLibrary()
        Container.shared.libraryService.register { library }

        let viewModel = EditCopyViewModel(try copy(upc: Self.editedUPC, in: context))

        #expect(viewModel.hdrFormats == [.hdr10])
        #expect(viewModel.packaging?.getText() == "Standard case")
    }

    // MARK: - Helpers

    /// First launch: a title with two scanned 4K copies, one a steelbook with
    /// unknown HDR, the other a standard case. The steelbook copy is opened in
    /// its sheet, changed by `change` and saved through the real LibraryService.
    /// Everything holding the container is released before returning.
    private func launchAndEdit(_ change: (EditCopyViewModel) -> Void) throws {
        let container = try openStore()
        let posters = RecordingPosterStore()
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        let service = LibraryService()
        Container.shared.libraryService.register { service }

        let edited = try scannedCopy(upc: Self.editedUPC, packaging: #"{ "steelbook": true }"#)
        let other = try scannedCopy(upc: Self.otherUPC, hdr: nil,
                                    packaging: #"{ "steelbook": false, "slipcover": false, "memorabilia": false }"#)
        let title = Title(displayTitle: "How the Grinch Stole Christmas", kind: Kind.movie.rawValue, tmdbId: "8871",
                          copies: [edited, other])
        container.mainContext.insert(title)
        try container.mainContext.save()

        let viewModel = EditCopyViewModel(edited)
        change(viewModel)
        var successes = 0
        viewModel.saveCopy { successes += 1 }

        #expect(successes == 1, "The save didn't finish")
        #expect(viewModel.error == nil)

        Container.shared.reset()
    }

    /// A new launch: a new container on the same store, so only what was saved
    /// to disk can be read. The container is kept alive by the returned context.
    private func relaunch() throws -> ModelContext {
        let container = try openStore()
        relaunchedContainer = container
        return ModelContext(container)
    }

    private var relaunchedContainer: ModelContainer?

    private func openStore() throws -> ModelContainer {
        let schema = Schema(versionedSchema: RemasterSchemaV4.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: AppMigrationPlan.self, configurations: [configuration])
    }

    private func copy(upc: String, in context: ModelContext) throws -> Copy {
        let copies = try context.fetch(FetchDescriptor<Copy>()).filter { $0.upc == upc }
        #expect(copies.count == 1, "\(copies.count) copies with \(upc)")
        return try #require(copies.first)
    }

    /// A scanned 4K copy. A `nil` HDR leaves the key out, which the schema
    /// reads as unknown.
    private func scannedCopy(upc: String, hdr: String? = nil, packaging: String) throws -> Copy {
        var fields: [String] = [
            #""id": "0\#(upc)""#,
            #""barcodes": { "upc": "\#(upc)" }"#,
            #""upcTitle": "Retail \#(upc)""#,
            #""editionFlags": {}"#,
            #""packaging": \#(packaging)"#,
            #""title": { "tmdbId": "8871", "kind": "movie", "name": "How the Grinch Stole Christmas" }"#,
            #""unmatchedTitle": false"#,
        ]
        if let hdr { fields.append(#""hdr": \#(hdr)"#) }
        let edition = try Fixtures.decode("{ \(fields.joined(separator: ", ")) }")
        return Copy(upc: upc, ean: nil, kind: Kind.movie.rawValue, tmdbId: "8871",
                    ownedFormats: [DiscFormat.uhd.rawValue], edition: edition)
    }
}
