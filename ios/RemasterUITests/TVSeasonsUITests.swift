//
//  TVSeasonsUITests.swift
//  RemasterUITests
//
//  A show owned season by season (RMSTR-79), end to end: scanned discs are
//  saved with the seasons in their retail title (AC 1), a second season is
//  another copy under the same card (AC 5), the card counts the seasons owned
//  (AC 6), and the title page lists the copies by season (AC 7), notes a
//  season on two copies (AC 8) and a show owned in full (AC 9).
//
//  The app launches with SIMULATED_SERVICES, so lookups come from
//  ios/Mocks/Editions.bundle and the season count from Titles.bundle/Details:
//  - Rick and Morty: Season 7 (883929815852), DVD, and Season 8
//    (883929838790), Blu-ray: TMDB 60625, 9 seasons.
//  - WandaVision: The Complete Series (786936900378): TMDB 85271, 1 season.
//
//  "-formatFilter All" shows every card, and "-showTitleDetailSortMode bySeason"
//  pins the title page's sort for shows, since both are kept in UserDefaults
//  across launches and these tests never change them.
//

import XCTest

@MainActor
final class TVSeasonsUITests: XCTestCase {
    private var app: XCUIApplication!

    /// How long any step may take; these tests chain several scans and saves.
    private let wait: TimeInterval = 15

    private let season7 = "883929815852"
    private let season8 = "883929838790"
    private let wandaVision = "786936900378"

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["SIMULATED_SERVICES", "-formatFilter", "All", "-showTitleDetailSortMode", "bySeason"]
        app.launch()
    }

    // MARK: AC 1, 5, 6, 7

    func testTwoSeasonsAreTwoCopiesOfOneShow() throws {
        openConfirm(season7)
        XCTAssertEqual(seasonsLink.label, "Seasons, Season 7", "The seasons weren't pre-filled from the retail title")
        XCTAssertEqual(addButton.label, "Add to Library")
        addButton.tap()
        dismissBanner()

        openConfirm(season8)
        XCTAssertEqual(seasonsLink.label, "Seasons, Season 8")
        XCTAssertEqual(addButton.label, "Add as Another Copy", "Another season of a show you own should be another copy")
        addButton.tap()
        dismissBanner()

        openLibrary()
        let card = card(titled: "Rick and Morty")
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for Rick and Morty. Cards: \(cardLabels)")
        XCTAssertEqual(cards.count, 1, "Two seasons of one show made \(cards.count) cards: \(cardLabels)")
        XCTAssertTrue(card.label.contains("2 seasons"), "The card doesn't count the seasons: \(card.label)")

        openDetail(titled: "Rick and Morty")

        XCTAssertEqual(element("page.titleDetail.seasonsOwned").label, "Seasons, 7-8 (2 seasons)")
        XCTAssertEqual(element("page.titleDetail.copiesOwned").label, "Copies, 2")
        XCTAssertTrue(staticText(endingWith: "2 seasons · 2 copies").exists, "The subtitle doesn't count seasons, then copies")
        XCTAssertFalse(element("page.titleDetail.seasonsOwned.footer").exists, "A shared-season note with no shared season")

        // Scroll in short drags, noting where each copy's header first shows:
        // on iPhone Duo's outer screen they're below the fold, and may not
        // both fit on screen at once.
        let season7Header = staticText(caseInsensitive: "Season 7")
        let season8Header = staticText(caseInsensitive: "Season 8")
        var season7Step: Int?
        var season8Step: Int?
        for step in 0..<12 {
            if season7Step == nil, season7Header.exists { season7Step = step }
            if season8Step == nil, season8Header.exists { season8Step = step }
            if season7Step != nil, season8Step != nil { break }
            dragUp()
        }
        let first = try XCTUnwrap(season7Step, "The copies aren't headed by their seasons")
        let second = try XCTUnwrap(season8Step, "No section headed Season 8")
        if first == second {
            XCTAssertLessThan(season7Header.frame.minY, season8Header.frame.minY, "By Season didn't list Season 7 first")
        } else {
            XCTAssertLessThan(first, second, "By Season didn't list Season 7 first")
        }
    }

    // MARK: AC 8

    func testASeasonOnTwoCopiesCountsOnce() {
        openConfirm(season7)
        addButton.tap()
        dismissBanner()

        // Season 8's disc, said to cover Seasons 7-8.
        openConfirm(season8)
        scrollAboveAddBar(seasonsLink)
        seasonsLink.tap()
        XCTAssertTrue(element("page.chooseSeasons.scope.specific").waitForExistence(timeout: wait), "The Seasons screen didn't open")
        // The grid can start below the fold on iPhone Duo's outer screen.
        let seasonSeven = app.buttons["card.season.7"].firstMatch
        for _ in 0..<8 where !(seasonSeven.exists && seasonSeven.isHittable) { dragUp() }
        XCTAssertTrue(seasonSeven.waitForExistence(timeout: wait), "The Seasons screen shows no grid")
        seasonSeven.tap()
        goBack()
        XCTAssertTrue(seasonsLink.waitForExistence(timeout: wait), "Back didn't return to the confirm sheet")
        XCTAssertEqual(seasonsLink.label, "Seasons, Seasons 7-8")
        addButton.tap()
        dismissBanner()

        openLibrary()
        openDetail(titled: "Rick and Morty")

        XCTAssertEqual(element("page.titleDetail.seasonsOwned").label, "Seasons, 7-8 (2 seasons)", "Season 7 was counted twice")
        XCTAssertEqual(element("page.titleDetail.seasonsOwned.footer").label, "Season 7 is on 2 copies. It counts once.")

        let copyNote = element("page.titleDetail.copySection.seasonOverlap")
        for _ in 0..<4 where !copyNote.exists { app.swipeUp() }
        XCTAssertTrue(copyNote.waitForExistence(timeout: wait), "The Season 7 copy has no note")
        XCTAssertEqual(copyNote.label, "Season 7 is also in Seasons 7-8. It counts once.")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "page.titleDetail.copySection.seasonOverlap").count, 1,
                       "The Seasons 7-8 copy shouldn't have a note")
    }

    // MARK: AC 9

    func testACompleteSeriesIsOwnedInFull() {
        openConfirm(wandaVision)
        XCTAssertEqual(seasonsLink.label, "Seasons, Complete series")
        addButton.tap()
        dismissBanner()

        openLibrary()
        let card = card(titled: "WandaVision")
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for WandaVision. Cards: \(cardLabels)")
        XCTAssertTrue(card.label.contains("Complete series"), "The card doesn't say Complete series: \(card.label)")

        openDetail(titled: "WandaVision")

        XCTAssertEqual(element("page.titleDetail.seasonsOwned").label, "Seasons, Complete series")
        XCTAssertEqual(element("page.titleDetail.seasonsOwned.complete").label, "WandaVision counts as owned in full.")
        XCTAssertFalse(element("page.titleDetail.seasonsOwned.footer").exists)
    }

    // MARK: Helpers

    /// On iPhone Duo's outer screen the confirm sheet's rows can start under
    /// its bottom bar, where a tap lands on the bar; swipe until the row is clear.
    private func scrollAboveAddBar(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let form = app.collectionViews.firstMatch
        for _ in 0..<5 where element.frame.maxY > addButton.frame.minY {
            form.swipeUp(velocity: .slow)
        }
        XCTAssertLessThanOrEqual(element.frame.maxY, addButton.frame.minY, "\(element.identifier) is still under the Add bar", file: file, line: line)
    }

    /// Scrolls the screen a little, so nothing in between is skipped.
    private func dragUp() {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    private var seasonsLink: XCUIElement {
        app.buttons["page.confirm.season.link"].firstMatch
    }

    private var addButton: XCUIElement {
        app.buttons["page.confirm.add"].firstMatch
    }

    private var cards: XCUIElementQuery {
        app.buttons.matching(identifier: "page.library.card")
    }

    private var cardLabels: [String] {
        cards.allElementsBoundByIndex.map(\.label)
    }

    private func card(titled title: String) -> XCUIElement {
        cards.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func staticText(endingWith suffix: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", suffix)).firstMatch
    }

    /// Section headers are drawn uppercased, so they're matched without regard to case.
    private func staticText(caseInsensitive label: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", label)).firstMatch
    }

    private var banner: XCUIElement {
        app.descendants(matching: .any)["banner.added"].firstMatch
    }

    private var manualEntryField: XCUIElement {
        app.textFields["page.scanning.manualEntry.field"]
    }

    /// Opens the scanner from Library's + menu, looks up the barcode and waits for the confirm sheet.
    private func openConfirm(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: wait), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let scan = app.collectionViews.buttons["Scan a Shelf"].firstMatch
        XCTAssertTrue(scan.waitForExistence(timeout: wait), "The + menu has no Scan a Shelf", file: file, line: line)
        scan.tap()

        XCTAssertTrue(manualEntryField.waitForExistence(timeout: wait), "Manual entry field didn't appear", file: file, line: line)
        manualEntryField.tapAndType(barcode, file: file, line: line)
        app.buttons["page.scanning.manualEntry.search"].tap()

        XCTAssertTrue(app.staticTexts["page.confirm.title"].waitForExistence(timeout: wait), "Confirm sheet didn't appear", file: file, line: line)
        XCTAssertTrue(seasonsLink.waitForExistence(timeout: wait), "A TV disc's confirm sheet has no Seasons row", file: file, line: line)
    }

    private func dismissBanner(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(banner.waitForExistence(timeout: wait), "The disc wasn't saved", file: file, line: line)
        banner.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: wait), "Banner didn't dismiss", file: file, line: line)
    }

    private func openLibrary(file: StaticString = #filePath, line: UInt = #line) {
        let library = app.buttons.matching(NSPredicate(format: "identifier == 'tab.library' OR label == 'Library'")).firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: wait), "Library tab is missing", file: file, line: line)
        library.tap()
    }

    private func openDetail(titled title: String, file: StaticString = #filePath, line: UInt = #line) {
        let card = card(titled: title)
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for \(title). Cards: \(cardLabels)", file: file, line: line)
        card.tap()
        XCTAssertTrue(app.staticTexts["page.titleDetail.title"].waitForExistence(timeout: wait),
                      "Tapping the \(title) card didn't open its details", file: file, line: line)
    }

    /// By the back button's identifier: on iPhone Duo the toolbar is a vertical
    /// rail outside the NavigationBar element.
    private func goBack() {
        let back = app.buttons["BackButton"].firstMatch
        if back.exists {
            back.tap()
        } else {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
    }
}
