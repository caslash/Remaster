//
//  MigrationTests.swift
//  RemasterTests
//
//  Existing libraries move to schema V2 (RMSTR-75 AC 1): a store written with
//  RemasterSchemaV1 (copies only, each with its own poster) is opened the way
//  the app opens it, through AppMigrationPlan, and comes out with one Title per
//  kind + TMDB ID (one per unmatched copy), the copies under it, and each
//  poster moved to its title.
//
//  The store is on disk in a temporary folder, written by a V1 container that's
//  released before the current schema's container opens it, as an app update
//  would. Since RMSTR-79 that's V4, so the store goes through every stage, V1 → V4.
//
//  RMSTR-63 also adds the V2 → V3 stage on its own, for libraries already on
//  V2: every copy and title comes through, and no copy has an edit yet.
//
//  RMSTR-79 adds the V3 → V4 stage: a TV copy whose old season note is exactly
//  "Complete Series" becomes a complete series copy; any other note is kept as
//  it was and the copy's seasons stay unset.
//

import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("Migrating the library schema", .serialized)
final class MigrationTests {
    private let folder: URL
    private var storeURL: URL { folder.appending(path: "Library.store") }

    init() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "MigrationTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("Copies of one title end up under one title, named by the newest copy's TMDB name")
    func groupsCopiesByTitle() throws {
        try writeV1Store { context in
            context.insert(try v1Copy(upc: "786936900001", title: Self.grinch, daysAgo: 5))
            context.insert(try v1Copy(upc: "786936900002", title: Self.grinch, daysAgo: 1))
        }

        let context = try openMigrated()

        let titles = try context.fetch(FetchDescriptor<Title>())
        #expect(titles.count == 1, "\(titles.count) titles for one TMDB title")
        let title = try #require(titles.first)
        #expect(title.tmdbId == "8871")
        #expect(title.kind == Kind.movie.rawValue)
        #expect(title.displayTitle == "How the Grinch Stole Christmas")
        #expect(title.copies.count == 2)
    }

    @Test("Nothing is lost: every V1 copy is still there, with its barcode, formats and edition")
    func keepsEveryCopy() throws {
        try writeV1Store { context in
            context.insert(try v1Copy(upc: "786936900001", title: Self.grinch, formats: [.uhd, .bluray], daysAgo: 2))
            context.insert(try v1Copy(upc: "786936900003", title: Self.shrek2, formats: [.dvd], daysAgo: 1))
            context.insert(try v1Copy(upc: "0191329282809", title: nil, formats: [.dvd], daysAgo: 3))
        }

        let context = try openMigrated()

        let copies = try context.fetch(FetchDescriptor<Copy>(sortBy: [SortDescriptor(\.dateAdded)]))
        #expect(copies.map(\.upc) == ["0191329282809", "786936900001", "786936900003"])
        #expect(copies.allSatisfy { $0.title != nil }, "A copy was left without a title, so it has no card")
        let grinchCopy = try #require(copies.first { $0.upc == "786936900001" })
        #expect(grinchCopy.ownedFormats == [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue])
        #expect(grinchCopy.getEdition()?.title?.tmdbId == "8871", "The saved edition didn't survive the migration")
    }

    @Test("Each copy is named by its retail title, so copies of one title can be told apart")
    func copiesKeepRetailNames() throws {
        try writeV1Store { context in
            context.insert(try v1Copy(upc: "786936900001", title: Self.grinch, daysAgo: 1))
        }

        let context = try openMigrated()

        let copy = try #require(try context.fetch(FetchDescriptor<Copy>()).first)
        #expect(copy.displayTitle == "Retail 786936900001")
    }

    @Test("Unmatched copies each get a title of their own, named by their retail title")
    func unmatchedCopiesAreSeparate() throws {
        try writeV1Store { context in
            context.insert(try v1Copy(upc: "0191329282809", title: nil, daysAgo: 2))
            context.insert(try v1Copy(upc: "786936900009", title: nil, daysAgo: 1))
        }

        let context = try openMigrated()

        let titles = try context.fetch(FetchDescriptor<Title>())
        #expect(titles.count == 2, "Two unmatched discs were merged into one card")
        #expect(Set(titles.map(\.displayTitle)) == ["Retail 0191329282809", "Retail 786936900009"])
        #expect(titles.allSatisfy { $0.tmdbId == nil && $0.copies.count == 1 })
    }

    @Test("A stored poster moves to the copy's title, with its marker")
    func postersMoveToTitles() throws {
        let poster = Data("poster bytes".utf8)
        let marker = Date(timeIntervalSince1970: 1_800_000_000)
        try writeV1Store { context in
            context.insert(try v1Copy(upc: "786936900001", title: Self.grinch, daysAgo: 1, imageData: poster, posterUpdatedAt: marker))
            context.insert(try v1Copy(upc: "0191329282809", title: nil, daysAgo: 2))
        }

        let context = try openMigrated()

        let titles = try context.fetch(FetchDescriptor<Title>())
        let grinch = try #require(titles.first { $0.tmdbId == "8871" })
        #expect(grinch.imageData == poster, "The downloaded poster was lost, so it would be fetched again")
        #expect(grinch.posterUpdatedAt == marker)
        let unmatched = try #require(titles.first { $0.tmdbId == nil })
        #expect(unmatched.imageData == nil)
    }

    @Test("A title takes a poster from whichever of its copies had one")
    func posterFromAnyCopy() throws {
        let poster = Data("older copy's poster".utf8)
        try writeV1Store { context in
            context.insert(try v1Copy(upc: "786936900001", title: Self.grinch, daysAgo: 5, imageData: poster, posterUpdatedAt: .now))
            context.insert(try v1Copy(upc: "786936900002", title: Self.grinch, daysAgo: 1))
        }

        let context = try openMigrated()

        let title = try #require(try context.fetch(FetchDescriptor<Title>()).first)
        #expect(title.imageData == poster, "The newer copy had no poster, and the older copy's was dropped")
    }

    @Test("A title's last-updated date is its newest copy's, so the grid keeps its order")
    func updatedAtIsNewestCopy() throws {
        let newest = Date(timeIntervalSince1970: 1_800_000_000)
        try writeV1Store { context in
            let older = try v1Copy(upc: "786936900001", title: Self.grinch, daysAgo: 0)
            older.dateAdded = newest.addingTimeInterval(-86_400 * 3)
            let newer = try v1Copy(upc: "786936900002", title: Self.grinch, daysAgo: 0)
            newer.dateAdded = newest
            context.insert(older)
            context.insert(newer)
        }

        let context = try openMigrated()

        let title = try #require(try context.fetch(FetchDescriptor<Title>()).first)
        #expect(title.updatedAt == newest)
    }

    @Test("An empty V1 library migrates to an empty V2 library")
    func emptyLibrary() throws {
        try writeV1Store { _ in }

        let context = try openMigrated()

        #expect(try context.fetchCount(FetchDescriptor<Title>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Copy>()) == 0)
    }

    // MARK: - V2 → V3 (RMSTR-63)

    @Test("A V2 library migrates to V3 with every copy and title, and no edits")
    func v2LibraryMigratesToV3() throws {
        try writeV2Store { context in
            let grinch = try v2Copy(upc: "786936900001", title: Self.grinch, formats: [.uhd, .bluray])
            let grinchDVD = try v2Copy(upc: "786936900002", title: Self.grinch, formats: [.dvd])
            let unmatched = try v2Copy(upc: "0191329282809", title: nil, formats: [.dvd])
            context.insert(RemasterSchemaV2.Title(displayTitle: Self.grinch.name, kind: Self.grinch.kind.rawValue,
                                                  tmdbId: Self.grinch.tmdbId, copies: [grinch, grinchDVD]))
            context.insert(RemasterSchemaV2.Title(displayTitle: "Retail 0191329282809", copies: [unmatched]))
        }

        let context = try openMigrated()

        let titles = try context.fetch(FetchDescriptor<Title>())
        #expect(titles.count == 2)
        let copies = try context.fetch(FetchDescriptor<Copy>())
        #expect(copies.count == 3)
        #expect(copies.allSatisfy { $0.editableFieldsData == nil }, "A migrated copy came with an edit")
        #expect(copies.allSatisfy { $0.title != nil }, "A copy lost its title")

        let combo = try #require(copies.first { $0.upc == "786936900001" })
        #expect(combo.ownedFormats == [DiscFormat.uhd.rawValue, DiscFormat.bluray.rawValue])
        #expect(combo.effectiveFormats == [.uhd, .bluray])
        #expect(combo.getEdition()?.upcTitle == "Retail 786936900001")
    }

    // MARK: - V3 → V4 (RMSTR-79)

    @Test("A V3 copy noted Complete Series becomes a complete series copy")
    func completeSeriesNoteConverts() throws {
        try writeV3Store { context in
            let copy = try v3Copy(upc: "786936900378", title: Self.wandaVision, seasonNote: "Complete Series")
            context.insert(RemasterSchemaV3.Title(displayTitle: Self.wandaVision.name, kind: Self.wandaVision.kind.rawValue,
                                                  tmdbId: Self.wandaVision.tmdbId, copies: [copy]))
        }

        let context = try openMigrated()

        let copy = try #require(try context.fetch(FetchDescriptor<Copy>()).first)
        #expect(copy.getSeasonScope() == .complete)
        #expect(copy.title?.getSeasonScope() == .complete)
    }

    @Test("Any other season note is kept, and the copy's seasons stay unset", arguments: [
        "Seasons 1-3",
        "complete series",
        "Complete Series + extras",
    ])
    func otherNotesStayUnset(_ note: String) throws {
        try writeV3Store { context in
            let copy = try v3Copy(upc: "883929815852", title: Self.rickAndMorty, seasonNote: note)
            context.insert(RemasterSchemaV3.Title(displayTitle: Self.rickAndMorty.name, kind: Self.rickAndMorty.kind.rawValue,
                                                  tmdbId: Self.rickAndMorty.tmdbId, copies: [copy]))
        }

        let context = try openMigrated()

        let copy = try #require(try context.fetch(FetchDescriptor<Copy>()).first)
        #expect(copy.getSeasonScope() == nil)
        #expect(copy.seasonNote == note)
    }

    @Test("Copies with no season note come through V3 → V4 unchanged")
    func copiesWithoutNotes() throws {
        try writeV3Store { context in
            let movie = try v3Copy(upc: "786936900001", title: Self.grinch, seasonNote: nil)
            let show = try v3Copy(upc: "883929838790", title: Self.rickAndMorty, seasonNote: nil)
            context.insert(RemasterSchemaV3.Title(displayTitle: Self.grinch.name, kind: Self.grinch.kind.rawValue,
                                                  tmdbId: Self.grinch.tmdbId, copies: [movie]))
            context.insert(RemasterSchemaV3.Title(displayTitle: Self.rickAndMorty.name, kind: Self.rickAndMorty.kind.rawValue,
                                                  tmdbId: Self.rickAndMorty.tmdbId, copies: [show]))
        }

        let context = try openMigrated()

        let copies = try context.fetch(FetchDescriptor<Copy>())
        #expect(copies.count == 2)
        #expect(copies.allSatisfy { $0.seasonScopeData == nil && $0.seasonNote == nil })
        #expect(try context.fetch(FetchDescriptor<Title>()).count == 2)
    }

    // MARK: - Helpers

    /// Writes a store with schema V3 only, then releases the container.
    private func writeV3Store(_ fill: (ModelContext) throws -> Void) throws {
        let schema = Schema(versionedSchema: RemasterSchemaV3.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        try fill(context)
        try context.save()
    }

    /// A V3 copy saved from a lookup, with the free-text season note V3 had.
    private func v3Copy(upc: String, title: TMDBTitle, seasonNote: String?) throws -> RemasterSchemaV3.Copy {
        let copy = RemasterSchemaV3.Copy(
            upc: upc,
            ean: nil,
            kind: title.kind.rawValue,
            tmdbId: title.tmdbId,
            ownedFormats: [DiscFormat.bluray.rawValue],
            edition: try edition(upc: upc, title: title)
        )
        copy.seasonNote = seasonNote
        return copy
    }

    private static let wandaVision = TMDBTitle(tmdbId: "85271", kind: .tv, name: "WandaVision")
    private static let rickAndMorty = TMDBTitle(tmdbId: "60625", kind: .tv, name: "Rick and Morty")

    /// Writes a store with schema V2 only, then releases the container.
    private func writeV2Store(_ fill: (ModelContext) throws -> Void) throws {
        let schema = Schema(versionedSchema: RemasterSchemaV2.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        try fill(context)
        try context.save()
    }

    /// A V2 copy saved from a lookup, its retail title "Retail <upc>".
    private func v2Copy(upc: String, title: TMDBTitle?, formats: [DiscFormat]) throws -> RemasterSchemaV2.Copy {
        RemasterSchemaV2.Copy(
            upc: upc,
            ean: nil,
            kind: title?.kind.rawValue,
            tmdbId: title?.tmdbId,
            ownedFormats: formats.map(\.rawValue),
            edition: try edition(upc: upc, title: title)
        )
    }

    private static let grinch = TMDBTitle(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas", year: 2000)
    private static let shrek2 = TMDBTitle(tmdbId: "809", kind: .movie, name: "Shrek 2")

    /// Writes a store with schema V1 only, then releases the container.
    private func writeV1Store(_ fill: (ModelContext) throws -> Void) throws {
        let schema = Schema(versionedSchema: RemasterSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        try fill(context)
        try context.save()
    }

    /// Opens the store as the app does (App+Injection.swift): schema V4 through
    /// AppMigrationPlan. Returns a context on that container; the container is
    /// kept alive by the returned context.
    private func openMigrated() throws -> ModelContext {
        let schema = Schema(versionedSchema: RemasterSchemaV4.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, migrationPlan: AppMigrationPlan.self, configurations: [configuration])
        migratedContainer = container
        return ModelContext(container)
    }

    private var migratedContainer: ModelContainer?

    /// A V1 copy saved from a lookup, its retail title "Retail <upc>".
    private func v1Copy(upc: String, title: TMDBTitle?, formats: [DiscFormat] = [.uhd], daysAgo: Int,
                        imageData: Data? = nil, posterUpdatedAt: Date? = nil) throws -> RemasterSchemaV1.Copy {
        let edition = try edition(upc: upc, title: title)
        return RemasterSchemaV1.Copy(
            upc: upc,
            ean: nil,
            kind: title?.kind.rawValue,
            tmdbId: title?.tmdbId,
            ownedFormats: formats.map(\.rawValue),
            edition: edition,
            dateAdded: Date.now.addingTimeInterval(-Double(daysAgo) * 86_400),
            imageData: imageData,
            posterUpdatedAt: posterUpdatedAt
        )
    }

    /// The edition a lookup would have saved for `upc`, retail title "Retail <upc>".
    private func edition(upc: String, title: TMDBTitle?) throws -> Edition {
        var titleJSON = ""
        if let title {
            titleJSON = #""title": { "tmdbId": "\#(title.tmdbId)", "kind": "\#(title.kind.rawValue)", "name": "\#(title.name)" },"#
        }
        return try Fixtures.decode("""
        {
          "id": "\(upc)",
          "upcTitle": "Retail \(upc)",
          "barcodes": { "upc": "\(upc)" },
          "packaging": {},
          "editionFlags": {},
          \(titleJSON)
          "unmatchedTitle": \(title == nil)
        }
        """)
    }
}
