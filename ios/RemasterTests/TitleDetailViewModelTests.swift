//
//  TitleDetailViewModelTests.swift
//  RemasterTests
//
//  The title page (RMSTR-75): one section per copy, listed best first (highest
//  format, then best HDR, then newest) or newest first, with the choice kept
//  across launches; the single-copy details (AC 7); deleting the title; and
//  matching an unmatched copy to a title from this page (RMSTR-74).
//
//  The view model resolves LibraryManaging and PosterStore from Container.shared
//  when it's created, so each test registers a real LibraryService on a fresh
//  in-memory container, and a stand-in poster store, first.
//  Each test gets its own Container.shared (FactoryTesting's .container trait).
//
//  The sort is kept in UserDefaults.standard under "titleDetailSortMode", so the
//  suite is serialized, and each test starts with no saved value and puts back
//  whatever was there before.
//

import FactoryKit
import FactoryTesting
import Foundation
import SwiftData
import Testing
@testable import Remaster

@MainActor
@Suite("TitleDetailViewModel", .serialized, .container)
final class TitleDetailViewModelTests {
    private static let sortModeKey = "titleDetailSortMode"

    private let container: ModelContainer
    private let savedSortMode: String?

    init() throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: Copy.self, Title.self, configurations: configuration)
        self.container = container

        let posters = RecordingPosterStore()
        Container.shared.modelContainer.register { container }
        Container.shared.posterService.register { posters }
        // Registered explicitly: the test host app has already created a
        // LibraryService singleton on its real store, and .container copies the
        // singleton cache into each test.
        Container.shared.libraryService.register { LibraryService() }

        savedSortMode = UserDefaults.standard.string(forKey: Self.sortModeKey)
        UserDefaults.standard.removeObject(forKey: Self.sortModeKey)
    }

    deinit {
        if let savedSortMode {
            UserDefaults.standard.set(savedSortMode, forKey: Self.sortModeKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.sortModeKey)
        }
    }

    // MARK: - Best first (AC 8)

    @Test("With nothing saved, copies are listed best first")
    func defaultsToBestFirst() throws {
        let title = try seedTitle([])

        #expect(TitleDetailViewModel(title: title).sortMode == .bestFirst)
    }

    @Test("Best first puts the highest format first, whatever order they were added in")
    func bestFirstByFormat() throws {
        let uhd = try copy("uhd", formats: [.uhd], daysAgo: 3)
        let dvd = try copy("dvd", formats: [.dvd], daysAgo: 1)
        let bluray = try copy("bluray", formats: [.bluray], daysAgo: 2)
        let title = try seedTitle([dvd, uhd, bluray])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copies.map(\.upc) == ["uhd", "bluray", "dvd"])
    }

    @Test("A combo pack ranks by its highest format")
    func bestFirstUsesHighestOwnedFormat() throws {
        let combo = try copy("combo", formats: [.bluray, .uhd], daysAgo: 3)
        let bluray = try copy("bluray", formats: [.bluray], daysAgo: 1)
        let title = try seedTitle([bluray, combo])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copies.map(\.upc) == ["combo", "bluray"])
    }

    @Test("With the same format, the better HDR comes first")
    func bestFirstByHDR() throws {
        let hdr10 = try copy("hdr10", formats: [.uhd], hdr: ["HDR10"], daysAgo: 1)
        let dolbyVision = try copy("dv", formats: [.uhd], hdr: ["HDR10", "Dolby Vision"], daysAgo: 3)
        let hdr10Plus = try copy("hdr10plus", formats: [.uhd], hdr: ["HDR10+"], daysAgo: 2)
        let title = try seedTitle([hdr10, dolbyVision, hdr10Plus])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copies.map(\.upc) == ["dv", "hdr10plus", "hdr10"])
    }

    @Test("A copy with known HDR ranks above one whose HDR is unknown")
    func knownHDRRanksAboveUnknown() throws {
        let unknown = try copy("unknown", formats: [.uhd], hdr: nil, daysAgo: 1)
        let hdr10 = try copy("hdr10", formats: [.uhd], hdr: ["HDR10"], daysAgo: 2)
        let title = try seedTitle([unknown, hdr10])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copies.map(\.upc) == ["hdr10", "unknown"])
    }

    @Test("With the same format and HDR, the newer copy comes first")
    func bestFirstTiesBreakNewestFirst() throws {
        let older = try copy("older", formats: [.bluray], daysAgo: 5)
        let newer = try copy("newer", formats: [.bluray], daysAgo: 1)
        let title = try seedTitle([older, newer])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copies.map(\.upc) == ["newer", "older"])
    }

    @Test("A copy with a known format ranks above one with none")
    func knownFormatRanksAboveNone() throws {
        let none = try copy("none", formats: nil, daysAgo: 1)
        let dvd = try copy("dvd", formats: [.dvd], daysAgo: 2)
        let title = try seedTitle([none, dvd])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copies.map(\.upc) == ["dvd", "none"])
    }

    // MARK: - Newest first, remembered (AC 8)

    @Test("Newest first lists copies by the date they were added, newest at the top")
    func newestFirst() throws {
        let uhd = try copy("uhd", formats: [.uhd], daysAgo: 3)
        let dvd = try copy("dvd", formats: [.dvd], daysAgo: 1)
        let bluray = try copy("bluray", formats: [.bluray], daysAgo: 2)
        let title = try seedTitle([uhd, dvd, bluray])
        let viewModel = TitleDetailViewModel(title: title)

        viewModel.sortMode = .newestFirst

        #expect(viewModel.copies.map(\.upc) == ["dvd", "bluray", "uhd"])
    }

    @Test("Switching back to best first re-sorts the copies")
    func switchingBackReSorts() throws {
        let uhd = try copy("uhd", formats: [.uhd], daysAgo: 3)
        let dvd = try copy("dvd", formats: [.dvd], daysAgo: 1)
        let title = try seedTitle([uhd, dvd])
        let viewModel = TitleDetailViewModel(title: title)

        viewModel.sortMode = .newestFirst
        viewModel.sortMode = .bestFirst

        #expect(viewModel.copies.map(\.upc) == ["uhd", "dvd"])
    }

    @Test("The chosen sort is kept for the next title page opened")
    func sortIsRemembered() throws {
        let uhd = try copy("uhd", formats: [.uhd], daysAgo: 3)
        let dvd = try copy("dvd", formats: [.dvd], daysAgo: 1)
        let title = try seedTitle([uhd, dvd])
        TitleDetailViewModel(title: title).sortMode = .newestFirst

        let reopened = TitleDetailViewModel(title: title)

        #expect(reopened.sortMode == .newestFirst)
        #expect(reopened.copies.map(\.upc) == ["dvd", "uhd"], "The remembered sort wasn't applied when the page opened")
        #expect(UserDefaults.standard.string(forKey: Self.sortModeKey) == TitleDetailSortMode.newestFirst.rawValue)
    }

    @Test("A saved value the app doesn't recognise falls back to best first")
    func unrecognisedSavedSort() throws {
        UserDefaults.standard.set("alphabetical", forKey: Self.sortModeKey)
        let title = try seedTitle([])

        #expect(TitleDetailViewModel(title: title).sortMode == .bestFirst)
    }

    // MARK: - One copy or several (AC 3, AC 7)

    @Test("The highest format is taken across every copy of the title")
    func highestFormatAcrossCopies() throws {
        let title = try seedTitle([
            try copy("dvd", formats: [.dvd], daysAgo: 1),
            try copy("uhd", formats: [.uhd], daysAgo: 2),
        ])

        #expect(TitleDetailViewModel(title: title).highestFormat == .uhd)
    }

    @Test("A title with one copy exposes it, with its retail title and distributor")
    func singleCopyDetails() throws {
        let only = try copy("only", formats: [.bluray], distributor: "Warner Bros.", daysAgo: 1)
        let title = try seedTitle([only])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copy === only)
        #expect(viewModel.copyUPCTitle == "Edition only")
        #expect(viewModel.distributor == "Warner Bros.")
    }

    @Test("A title with several copies has no single copy, so no distributor in the subtitle")
    func severalCopiesHaveNoSingleCopy() throws {
        let title = try seedTitle([
            try copy("one", formats: [.bluray], distributor: "Warner Bros.", daysAgo: 1),
            try copy("two", formats: [.dvd], distributor: "Warner Bros.", daysAgo: 2),
        ])

        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.copy == nil)
        #expect(viewModel.distributor == nil)
        #expect(viewModel.copyUPCTitle == nil)
    }

    // MARK: - Delete from Library (AC 7)

    @Test("Delete from Library removes the title and its copy, then finishes")
    func deleteTitle() throws {
        let title = try seedTitle([try copy("only", formats: [.bluray], daysAgo: 1)])
        let viewModel = TitleDetailViewModel(title: title)
        var completions = 0

        viewModel.deleteTitle { completions += 1 }

        #expect(completions == 1)
        #expect(viewModel.error == nil)
        let context = ModelContext(container)
        #expect(try context.fetch(FetchDescriptor<Title>()).isEmpty, "The title is still in the store")
        #expect(try context.fetch(FetchDescriptor<Copy>()).isEmpty, "The copy outlived its title")
    }

    // MARK: - Matching an unmatched copy (RMSTR-74, AC 7)

    @Test("A pick moves the copy to a title for the pick, saved, and hands that title back")
    func pickCreatesTitle() throws {
        let unmatched = try copy("0191329282809", formats: [.dvd], daysAgo: 1)
        let title = try seedTitle([unmatched], displayTitle: "Grinch DVD", tmdbId: nil)
        let viewModel = TitleDetailViewModel(title: title)
        var handedBack: Title?

        viewModel.updateTitle(Self.grinch) { handedBack = $0 }

        #expect(viewModel.error == nil, "The match failed: \(String(describing: viewModel.error))")
        let newTitle = try #require(handedBack, "The page wasn't given the title to show")
        #expect(newTitle.tmdbId == "8871")
        #expect(newTitle.displayTitle == "How the Grinch Stole Christmas")
        #expect(unmatched.title === newTitle)

        let saved = try ModelContext(container).fetch(FetchDescriptor<Title>())
        #expect(saved.map(\.tmdbId) == ["8871"], "The unmatched title was left behind with no copies")
    }

    @Test("A pick of a title already owned joins its copies instead of adding a second card")
    func pickJoinsOwnedTitle() throws {
        let owned = Copy(title: Self.grinch, ownedFormats: [DiscFormat.bluray.rawValue])
        let ownedTitle = try seedTitle([owned], displayTitle: Self.grinch.name, tmdbId: Self.grinch.tmdbId)
        let unmatched = try copy("0191329282809", formats: [.dvd], daysAgo: 1)
        let unmatchedTitle = try seedTitle([unmatched], displayTitle: "Grinch DVD", tmdbId: nil)
        let viewModel = TitleDetailViewModel(title: unmatchedTitle)
        var handedBack: Title?

        viewModel.updateTitle(Self.grinch) { handedBack = $0 }

        #expect(viewModel.error == nil)
        #expect(handedBack === ownedTitle)
        #expect(ownedTitle.copies.count == 2)

        let context = ModelContext(container)
        #expect(try context.fetch(FetchDescriptor<Title>()).count == 1, "Two cards for one title")
        #expect(try context.fetch(FetchDescriptor<Copy>()).count == 2, "A copy was lost")
    }

    // MARK: - Helpers

    /// The title the Grinch disc is matched to (RMSTR-74).
    private static let grinch = TMDBTitle(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas", year: 2000,
                                          posterURL: URL(string: "https://image.tmdb.org/t/p/w500/1WZbbPApEivA421gCOluuzMMKCk.jpg"))

    /// Saves a title with the given copies and returns it.
    private func seedTitle(_ copies: [Copy], displayTitle: String = "Test Title", tmdbId: String? = "1") throws -> Title {
        let title = Title(displayTitle: displayTitle, kind: Kind.movie.rawValue, tmdbId: tmdbId)
        container.mainContext.insert(title)
        for copy in copies {
            container.mainContext.insert(copy)
            copy.title = title
        }
        try container.mainContext.save()
        return title
    }

    /// A scanned copy whose UPC doubles as its name in the expectations.
    private func copy(_ upc: String, formats: [DiscFormat]?, hdr: [String]? = nil, distributor: String? = nil, daysAgo: Int) throws -> Copy {
        var fields = [
            #""id": "\#(upc)""#,
            #""upcTitle": "Edition \#(upc)""#,
            #""barcodes": { "upc": "\#(upc)" }"#,
            #""packaging": {}"#,
            #""editionFlags": {}"#,
            #""unmatchedTitle": true"#,
        ]
        if let hdr {
            fields.append(#""hdr": [\#(hdr.map { "\"\($0)\"" }.joined(separator: ", "))]"#)
        }
        if let distributor {
            fields.append(#""distributor": "\#(distributor)""#)
        }
        let edition = try Fixtures.decode("{ \(fields.joined(separator: ", ")) }")

        return Copy(
            upc: upc,
            ean: nil,
            kind: Kind.movie.rawValue,
            tmdbId: nil,
            ownedFormats: formats?.map(\.rawValue),
            edition: edition,
            dateAdded: Date.now.addingTimeInterval(-Double(daysAgo) * 86_400)
        )
    }
}
