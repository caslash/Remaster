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
//  RMSTR-79: a show's page also sorts By Season (its default), says which
//  seasons are owned and which are on more than one copy, and notes when the
//  show is owned in full. Shows keep their sort apart from movies'.
//
//  The sort is kept in UserDefaults.standard under "titleDetailSortMode"
//  (movies, and titles of unknown kind) and "showTitleDetailSortMode" (shows),
//  so the suite is serialized, and each test starts with neither saved and puts
//  back whatever was there before.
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
    private static let showSortModeKey = "showTitleDetailSortMode"

    private let container: ModelContainer
    private let savedSortMode: String?
    private let savedShowSortMode: String?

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
        savedShowSortMode = UserDefaults.standard.string(forKey: Self.showSortModeKey)
        UserDefaults.standard.removeObject(forKey: Self.showSortModeKey)
    }

    deinit {
        if let savedSortMode {
            UserDefaults.standard.set(savedSortMode, forKey: Self.sortModeKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.sortModeKey)
        }
        if let savedShowSortMode {
            UserDefaults.standard.set(savedShowSortMode, forKey: Self.showSortModeKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.showSortModeKey)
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

    // MARK: - By Season (RMSTR-79 AC 7)

    @Test("With nothing saved, a show's copies are listed by season")
    func showDefaultsToBySeason() throws {
        let title = try seedShow([])

        #expect(TitleDetailViewModel(title: title).sortMode == .bySeason)
    }

    @Test("A saved value the app doesn't recognise falls back to By Season for a show")
    func unrecognisedShowSort() throws {
        UserDefaults.standard.set("alphabetical", forKey: Self.showSortModeKey)
        let title = try seedShow([])

        #expect(TitleDetailViewModel(title: title).sortMode == .bySeason)
    }

    @Test("A show's sort is kept apart from a movie's")
    func showSortIsSeparate() throws {
        let show = try seedShow([])
        let movie = try seedTitle([], displayTitle: "Shrek", tmdbId: "808")

        TitleDetailViewModel(title: show).sortMode = .newestFirst

        #expect(UserDefaults.standard.string(forKey: Self.showSortModeKey) == TitleDetailSortMode.newestFirst.rawValue)
        #expect(UserDefaults.standard.string(forKey: Self.sortModeKey) == nil, "Sorting a show changed the movies' sort")
        #expect(TitleDetailViewModel(title: movie).sortMode == .bestFirst)
        #expect(TitleDetailViewModel(title: show).sortMode == .newestFirst)
    }

    @Test("Only a show offers By Season")
    func sortOptionsByKind() throws {
        let show = try seedShow([])
        let movie = try seedTitle([], tmdbId: "808")

        #expect(TitleDetailViewModel(title: show).sortModeOptions == [.newestFirst, .bestFirst, .bySeason])
        #expect(TitleDetailViewModel(title: movie).sortModeOptions == [.newestFirst, .bestFirst])
    }

    @Test("A title of unknown kind sorts like a movie")
    func unknownKindSortsLikeAMovie() throws {
        let title = try seedTitle([], tmdbId: nil, kind: nil)
        let viewModel = TitleDetailViewModel(title: title)

        #expect(viewModel.sortMode == .bestFirst)
        #expect(!viewModel.sortModeOptions.contains(.bySeason))
        viewModel.sortMode = .newestFirst
        #expect(UserDefaults.standard.string(forKey: Self.sortModeKey) == TitleDetailSortMode.newestFirst.rawValue)
    }

    @Test("By Season lists the complete series first, then by lowest season, then copies with no seasons")
    func bySeasonOrder() throws {
        let title = try seedShow([
            try tvCopy("s4-5", .specific(seasons: [4, 5])),
            try tvCopy("none", nil),
            try tvCopy("s1-3", .specific(seasons: [3, 1, 2])),
            try tvCopy("complete", .complete),
            try tvCopy("s2", .specific(seasons: [2])),
        ])

        #expect(TitleDetailViewModel(title: title).copies.map(\.upc) == ["complete", "s1-3", "s2", "s4-5", "none"])
    }

    @Test("Copies that start on the same season, or have none set, are listed best first")
    func bySeasonTiesGoBestFirst() throws {
        let title = try seedShow([
            try tvCopy("s1-dvd", .specific(seasons: [1, 2]), formats: [.dvd]),
            try tvCopy("s1-uhd", .specific(seasons: [1]), formats: [.uhd]),
            try tvCopy("none-dvd", nil, formats: [.dvd]),
            try tvCopy("none-bluray", nil, formats: [.bluray]),
            try tvCopy("complete-old", .complete, formats: [.dvd], daysAgo: 5),
            try tvCopy("complete-new", .complete, formats: [.dvd], daysAgo: 1),
        ])

        #expect(TitleDetailViewModel(title: title).copies.map(\.upc) == [
            "complete-new", "complete-old", "s1-uhd", "s1-dvd", "none-bluray", "none-dvd",
        ])
    }

    // MARK: - Seasons you own (RMSTR-79 AC 6, AC 7, AC 9)

    @Test("A show's seasons are combined across its copies, each counted once")
    func combinesSeasons() throws {
        let title = try seedShow([
            try tvCopy("a", .specific(seasons: [1, 2, 3])),
            try tvCopy("b", .specific(seasons: [3, 4])),
            try tvCopy("c", nil),
        ])
        let viewModel = TitleDetailViewModel(title: title)

        #expect(title.getSeasonScope() == .specific(seasons: [1, 2, 3, 4]))
        #expect(viewModel.ownedSeasons == [1, 2, 3, 4])
        #expect(viewModel.ownedSeasonsLabel == "1-4 (4 seasons)")
    }

    @Test("One season owned reads in the singular")
    func oneSeasonLabel() throws {
        let viewModel = TitleDetailViewModel(title: try seedShow([try tvCopy("a", .specific(seasons: [3]))]))

        #expect(viewModel.ownedSeasonsLabel == "3 (1 season)")
    }

    @Test("Any complete series copy makes the show owned in full")
    func completeWins() throws {
        let title = try seedShow([
            try tvCopy("a", .specific(seasons: [1])),
            try tvCopy("b", .complete),
        ])
        let viewModel = TitleDetailViewModel(title: title)

        #expect(title.getSeasonScope() == .complete)
        #expect(viewModel.ownedSeasons == nil)
        #expect(viewModel.ownedSeasonsLabel == "Complete series")
    }

    @Test("A show with no seasons set, or a movie, has no seasons owned")
    func noSeasonsOwned() throws {
        let show = try seedShow([try tvCopy("a", nil)])
        let movie = try seedTitle([try copy("m", formats: [.dvd], daysAgo: 1)], tmdbId: "808")

        #expect(show.getSeasonScope() == nil)
        #expect(TitleDetailViewModel(title: show).titleSeasonScope == nil)
        #expect(movie.getSeasonScope() == nil)
        #expect(!TitleDetailViewModel(title: movie).isTV)
    }

    // MARK: - Seasons on more than one copy (RMSTR-79 AC 8)

    @Test("One season on two copies is named once, with the copy count")
    func oneSharedSeason() throws {
        let viewModel = TitleDetailViewModel(title: try seedShow([
            try tvCopy("set", .specific(seasons: [1, 2, 3])),
            try tvCopy("s3", .specific(seasons: [3])),
        ]))

        #expect(viewModel.sharedSeasons == [3: 2])
        #expect(viewModel.sharedSeasonsNote == "Season 3 is on 2 copies. It counts once.")
    }

    @Test("Several seasons on the same number of copies give that count")
    func severalSharedSeasonsSameCount() throws {
        let viewModel = TitleDetailViewModel(title: try seedShow([
            try tvCopy("a", .specific(seasons: [1, 2, 3])),
            try tvCopy("b", .specific(seasons: [2, 3, 4])),
        ]))

        #expect(viewModel.sharedSeasonsNote == "Seasons 2-3 are on 2 copies. They count once.")
    }

    @Test("Seasons on different numbers of copies say more than one copy")
    func severalSharedSeasonsMixedCounts() throws {
        let viewModel = TitleDetailViewModel(title: try seedShow([
            try tvCopy("a", .specific(seasons: [1, 2, 3])),
            try tvCopy("b", .specific(seasons: [2, 3])),
            try tvCopy("c", .specific(seasons: [3])),
        ]))

        #expect(viewModel.sharedSeasons == [2: 2, 3: 3])
        #expect(viewModel.sharedSeasonsNote == "Seasons 2-3 are on more than one copy. They count once.")
    }

    @Test("No shared seasons, or a complete series, gives no shared-season note")
    func noSharedSeasonsNote() throws {
        let separate = TitleDetailViewModel(title: try seedShow([
            try tvCopy("a", .specific(seasons: [7])),
            try tvCopy("b", .specific(seasons: [8])),
        ]))
        let complete = TitleDetailViewModel(title: try seedTitle([
            try tvCopy("c", .complete),
            try tvCopy("d", .specific(seasons: [1])),
            try tvCopy("e", .specific(seasons: [1])),
        ], tmdbId: "2316", kind: .tv))

        #expect(separate.sharedSeasonsNote == nil)
        #expect(complete.sharedSeasonsNote == nil, "The complete series note replaces it")
    }

    @Test("A copy inside a set says which set has its season; the set says nothing")
    func copyInsideASet() throws {
        let set = try tvCopy("set", .specific(seasons: [1, 2, 3]))
        let single = try tvCopy("s3", .specific(seasons: [3]))
        let viewModel = TitleDetailViewModel(title: try seedShow([set, single]))

        #expect(viewModel.getCopySeasonOverlapNote(single) == "Season 3 is also in Seasons 1-3. It counts once.")
        #expect(viewModel.getCopySeasonOverlapNote(set) == nil)
    }

    @Test("Several seasons inside a set use the plural")
    func seasonsInsideASet() throws {
        let set = try tvCopy("set", .specific(seasons: [1, 2, 3]))
        let pair = try tvCopy("pair", .specific(seasons: [2, 3]))
        let viewModel = TitleDetailViewModel(title: try seedShow([set, pair]))

        #expect(viewModel.getCopySeasonOverlapNote(pair) == "Seasons 2-3 are also in Seasons 1-3. They count once.")
    }

    @Test("Two copies of the same seasons each say another copy has them")
    func identicalCopies() throws {
        let first = try tvCopy("a", .specific(seasons: [7]))
        let second = try tvCopy("b", .specific(seasons: [7]))
        let viewModel = TitleDetailViewModel(title: try seedShow([first, second]))

        #expect(viewModel.getCopySeasonOverlapNote(first) == "Season 7 is also on another copy. It counts once.")
        #expect(viewModel.getCopySeasonOverlapNote(second) == "Season 7 is also on another copy. It counts once.")
    }

    @Test("A season on three copies counts them all, this one included")
    func seasonOnThreeCopies() throws {
        let first = try tvCopy("a", .specific(seasons: [3]))
        let second = try tvCopy("b", .specific(seasons: [3]))
        let set = try tvCopy("set", .specific(seasons: [1, 2, 3]))
        let viewModel = TitleDetailViewModel(title: try seedShow([first, second, set]))

        #expect(viewModel.getCopySeasonOverlapNote(first) == "Season 3 is on 3 copies. It counts once.")
        #expect(viewModel.getCopySeasonOverlapNote(set) == nil)
    }

    @Test("Copies that only partly overlap get no copy note")
    func partialOverlapHasNoCopyNote() throws {
        let first = try tvCopy("a", .specific(seasons: [1, 2, 3]))
        let second = try tvCopy("b", .specific(seasons: [3, 4, 5]))
        let viewModel = TitleDetailViewModel(title: try seedShow([first, second]))

        #expect(viewModel.getCopySeasonOverlapNote(first) == nil)
        #expect(viewModel.getCopySeasonOverlapNote(second) == nil)
        #expect(viewModel.sharedSeasonsNote == "Season 3 is on 2 copies. It counts once.")
    }

    @Test("A complete series copy, or a copy with no seasons, gets no copy note")
    func noCopyNoteWithoutSpecificSeasons() throws {
        let complete = try tvCopy("complete", .complete)
        let unset = try tvCopy("unset", nil)
        let single = try tvCopy("s1", .specific(seasons: [1]))
        let viewModel = TitleDetailViewModel(title: try seedShow([complete, unset, single]))

        #expect(viewModel.getCopySeasonOverlapNote(complete) == nil)
        #expect(viewModel.getCopySeasonOverlapNote(unset) == nil)
        #expect(viewModel.getCopySeasonOverlapNote(single) == nil, "A complete series has its own note")
    }

    // MARK: - Helpers

    /// The title the Grinch disc is matched to (RMSTR-74).
    private static let grinch = TMDBTitle(tmdbId: "8871", kind: .movie, name: "How the Grinch Stole Christmas", year: 2000,
                                          posterURL: URL(string: "https://image.tmdb.org/t/p/w500/1WZbbPApEivA421gCOluuzMMKCk.jpg"))

    /// Saves a title with the given copies and returns it.
    private func seedTitle(_ copies: [Copy], displayTitle: String = "Test Title", tmdbId: String? = "1", kind: Kind? = .movie) throws -> Title {
        let title = Title(displayTitle: displayTitle, kind: kind?.rawValue, tmdbId: tmdbId)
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

    /// Saves a show with the given copies and returns it.
    private func seedShow(_ copies: [Copy]) throws -> Title {
        try seedTitle(copies, displayTitle: "Rick and Morty", tmdbId: "60625", kind: .tv)
    }

    /// A TV copy covering the given seasons (nil: not set), named by its UPC.
    private func tvCopy(_ upc: String, _ seasons: SeasonScope?, formats: [DiscFormat]? = [.dvd], daysAgo: Int = 1) throws -> Copy {
        let item = try copy(upc, formats: formats, daysAgo: daysAgo)
        item.kind = Kind.tv.rawValue
        try item.setSeasonScope(seasons)
        return item
    }
}
