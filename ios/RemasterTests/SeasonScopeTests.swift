//
//  SeasonScopeTests.swift
//  RemasterTests
//
//  The seasons a TV copy covers (RMSTR-79): reading them from a retail title
//  (AC 1, which pre-fills the confirm sheet), the text the app shows for them,
//  whether two copies overlap (AC 5), and how they're stored. A copy's seasons
//  are saved as JSON in Copy.seasonScopeData, so seasons saved in any order
//  must still load (they were an ordered set before 2026-12-17).
//

import Foundation
import Testing
@testable import Remaster

@Suite("SeasonScope")
struct SeasonScopeTests {
    // MARK: - Reading the retail title (AC 1)

    @Test("Season numbers after Season, Seasons or Series are read", arguments: [
        ("Rick and Morty: Season 7", [7]),
        ("Rick and Morty: Seasons 1-3", [1, 2, 3]),
        ("Rick and Morty: Seasons 1\u{2013}3", [1, 2, 3]),
        ("Friends: Seasons 1, 3 and 5", [1, 3, 5]),
        ("Seinfeld: Seasons 1 through 4", [1, 2, 3, 4]),
        ("The Wire: Seasons 1-3 & 5", [1, 2, 3, 5]),
        ("Doctor Who: Series 4", [4]),
        ("The Office: Season Four", [4]),
        ("The Office: Season 3 (4 Discs)", [3]),
    ])
    func readsNumberedSeasons(_ upcTitle: String, _ expected: [Int]) {
        #expect(SeasonScope(upcTitle: upcTitle) == .specific(seasons: Set(expected)))
    }

    @Test("Ordinal seasons are read", arguments: [
        ("Breaking Bad: The Fourth Season", [4]),
        ("The Sopranos: The Sixth and Final Season", [6]),
        ("Lost: The First and Second Seasons", [1, 2]),
    ])
    func readsOrdinalSeasons(_ upcTitle: String, _ expected: [Int]) {
        #expect(SeasonScope(upcTitle: upcTitle) == .specific(seasons: Set(expected)))
    }

    @Test("A complete series is read as Complete series", arguments: [
        "WandaVision: The Complete Series",
        "Seinfeld: The Complete Television Series",
        "Avatar: The Last Airbender - The Complete Animated Series",
    ])
    func readsCompleteSeries(_ upcTitle: String) {
        #expect(SeasonScope(upcTitle: upcTitle) == .complete)
    }

    @Test("A title that names no seasons gives nothing to pre-fill", arguments: [
        "Shrek",
        "Loki",
        "Rick and Morty",
    ])
    func noSeasonsInTitle(_ upcTitle: String) {
        #expect(SeasonScope(upcTitle: upcTitle) == nil)
    }

    @Test("Season 0 and a backwards range aren't trusted", arguments: [
        "Show: Season 0",
        "Show: Seasons 3-1",
    ])
    func rejectsImpossibleSeasons(_ upcTitle: String) {
        #expect(SeasonScope(upcTitle: upcTitle) == nil)
    }

    // MARK: - Text

    @Test("A selection reads Season for one, Seasons with runs for several", arguments: [
        (SeasonScope.specific(seasons: [3]), "Season 3"),
        (SeasonScope.specific(seasons: [3, 1, 2]), "Seasons 1-3"),
        (SeasonScope.specific(seasons: [5, 1, 3]), "Seasons 1, 3, 5"),
        (SeasonScope.specific(seasons: [1, 2, 3, 5]), "Seasons 1-3, 5"),
        (SeasonScope.specific(seasons: []), "Choose"),
        (SeasonScope.complete, "Complete series"),
    ])
    func selectionText(_ scope: SeasonScope, _ expected: String) {
        #expect(scope.selectionText == expected)
    }

    @Test("A range label joins consecutive seasons, whatever order they're in")
    func rangeLabel() {
        #expect(Set([9, 1, 2, 3, 7, 6]).rangeLabel == "1-3, 6-7, 9")
        #expect(Set([4]).rangeLabel == "4")
        #expect(Set<Int>().rangeLabel == "")
    }

    @Test("Only specific seasons have season numbers")
    func seasonsProperty() {
        #expect(SeasonScope.specific(seasons: [1, 2]).seasons == [1, 2])
        #expect(SeasonScope.complete.seasons == nil)
    }

    // MARK: - Overlap (AC 5)

    @Test("Specific seasons overlap only when they share a season")
    func specificOverlap() {
        let scope = SeasonScope.specific(seasons: [1, 2])

        #expect(scope.doesSelectionOverlap(with: [2, 3]))
        #expect(!scope.doesSelectionOverlap(with: [3]))
        #expect(!scope.doesSelectionOverlap(with: []))
    }

    @Test("A complete series overlaps every season")
    func completeOverlapsEverything() {
        #expect(SeasonScope.complete.doesSelectionOverlap(with: [9]))
    }

    // MARK: - Storage

    @Test("Seasons survive being saved and loaded")
    func roundTrip() throws {
        for scope in [SeasonScope.complete, .specific(seasons: [8, 1, 4])] {
            let data = try JSONEncoder().encode(scope)
            #expect(try JSONDecoder().decode(SeasonScope.self, from: data) == scope)
        }
    }

    @Test("Seasons saved out of order or repeated still load")
    func loadsUnorderedSeasons() throws {
        let data = Data(#"{ "specific": { "seasons": [3, 1, 2, 3] } }"#.utf8)

        #expect(try JSONDecoder().decode(SeasonScope.self, from: data) == .specific(seasons: [1, 2, 3]))
    }
}
