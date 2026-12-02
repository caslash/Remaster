//
//  MatchUnmatchedDiscUITests.swift
//  RemasterUITests
//
//  Matching a scanned disc whose title couldn't be identified (RMSTR-74), from
//  the confirm sheet: "Find This Title" opens the search pre-filled with the
//  disc's retail title, and picking a result returns to the sheet showing that
//  title, with the disc's own details unchanged.
//
//  The app launches with SIMULATED_SERVICES. The Grinch disc (0191329282809,
//  ios/Mocks/Editions.bundle/grinch.json) comes back with unmatchedTitle true,
//  no HDR and empty packaging. SimulatedTitleService only answers a query that
//  is exactly "grinch" (or "hoppers", "wandavision"), so the tests check the
//  pre-filled retail title and then search "grinch" instead.
//
//  Every wait uses `wait` (15 s), as in LibraryUITests: these tests chain a
//  lookup, a search and a save, which can be slow on the CI runner.
//

import XCTest

@MainActor
final class MatchUnmatchedDiscUITests: XCTestCase {
    private var app: XCUIApplication!

    private let wait: TimeInterval = 15

    private static let grinchUPC = "0191329282809"
    private static let retailTitle = "Dr. Seuss' How the Grinch Stole Christmas"
    private static let pickedTitle = "How the Grinch Stole Christmas"

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["SIMULATED_SERVICES"]
        app.launch()
    }

    // MARK: The confirm sheet for an unmatched disc

    func testUnmatchedDiscOffersFindThisTitle() {
        openConfirm(Self.grinchUPC)

        XCTAssertEqual(confirmTitle.label, Self.retailTitle, "The card doesn't show the retail title before a pick")
        XCTAssertTrue(titleNotConfirmedChip.exists, "The card doesn't say the title couldn't be confirmed")
        XCTAssertTrue(findThisTitle.exists, "No Find This Title on an unmatched disc")
        XCTAssertFalse(notThisTitle.exists, "An unmatched disc offers Not this title instead of Find This Title")
        XCTAssertTrue(addToLibrary.isEnabled, "Add to Library is disabled, so the disc can't be saved as it is")
    }

    func testMatchedDiscDoesNotOfferFindThisTitle() {
        openConfirm("043396648654")

        XCTAssertTrue(notThisTitle.exists, "A matched disc has no Not this title")
        XCTAssertFalse(findThisTitle.exists, "A matched disc offers Find This Title")
        XCTAssertFalse(titleNotConfirmedChip.exists, "A matched disc says Title not confirmed")
    }

    // MARK: Find This Title opens the search pre-filled

    func testFindThisTitlePrefillsTheRetailTitle() {
        openConfirm(Self.grinchUPC)

        findThisTitle.tap()

        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Find This Title didn't open the search")
        XCTAssertEqual(searchField.value as? String, Self.retailTitle, "The search isn't pre-filled with the disc's retail title")
        XCTAssertTrue(app.staticTexts["We found this disc, not its title"].exists, "The search doesn't show the unmatched-disc card")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", Self.grinchUPC)).firstMatch.exists, "The unmatched-disc card doesn't show the disc's UPC")
    }

    func testThePrefilledTextCanBeEdited() {
        openConfirm(Self.grinchUPC)
        findThisTitle.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Find This Title didn't open the search")

        searchFor("grinch")

        XCTAssertEqual(searchField.value as? String, "grinch", "The pre-filled text couldn't be replaced")
        XCTAssertTrue(result(named: Self.pickedTitle).waitForExistence(timeout: wait), "Searching grinch showed no \(Self.pickedTitle)")
    }

    // MARK: Picking a result returns to the confirm sheet

    func testPickingAResultReturnsToTheConfirmSheetWithThatTitle() {
        openConfirm(Self.grinchUPC)
        pickGrinch()

        XCTAssertTrue(searchField.waitForNonExistence(timeout: wait), "Picking a result didn't go back to the confirm sheet")
        XCTAssertTrue(confirmTitle.waitForExistence(timeout: wait), "The confirm sheet isn't showing after the pick")
        XCTAssertEqual(confirmTitle.label, Self.pickedTitle, "The card doesn't show the picked title's name")
        XCTAssertFalse(titleNotConfirmedChip.exists, "The card still says Title not confirmed after a pick")
        XCTAssertTrue(app.staticTexts["Some details missing"].exists, "The Grinch disc has no HDR or packaging, but the card doesn't say details are missing")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '2000'")).firstMatch.exists, "The card doesn't show the picked title's year")
    }

    func testAPickLeavesTheDiscsDetailsAndHasNoFormatStep() {
        openConfirm(Self.grinchUPC)
        pickGrinch()
        XCTAssertTrue(confirmTitle.waitForExistence(timeout: wait), "The confirm sheet isn't showing after the pick")

        XCTAssertTrue(formatSegment("4K UHD").isSelected, "The pick changed the disc's format")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", Self.grinchUPC)).firstMatch.exists, "The card lost the disc's UPC after the pick")
        XCTAssertFalse(app.navigationBars["Your Copy"].exists || app.staticTexts["Your Copy"].exists, "A pick from the confirm sheet went to the Your Copy format step")
        XCTAssertTrue(addToLibrary.isEnabled, "Add to Library is disabled after a pick")
    }

    func testAfterAPickTheSheetOffersNotThisTitle() {
        openConfirm(Self.grinchUPC)
        pickGrinch()
        XCTAssertTrue(confirmTitle.waitForExistence(timeout: wait), "The confirm sheet isn't showing after the pick")

        XCTAssertTrue(notThisTitle.waitForExistence(timeout: wait), "After a pick, the sheet has no Not this title")
        XCTAssertFalse(findThisTitle.exists, "After a pick, the sheet still offers Find This Title")
    }

    // MARK: Backing out changes nothing

    func testBackingOutOfSearchChangesNothing() {
        openConfirm(Self.grinchUPC)
        findThisTitle.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Find This Title didn't open the search")
        searchFor("grinch")
        XCTAssertTrue(result(named: Self.pickedTitle).waitForExistence(timeout: wait), "Searching grinch showed no results")

        goBack()

        XCTAssertTrue(searchField.waitForNonExistence(timeout: wait), "Back didn't leave the search")
        XCTAssertEqual(confirmTitle.label, Self.retailTitle, "Backing out of search changed the title")
        XCTAssertTrue(titleNotConfirmedChip.exists, "Backing out of search cleared Title not confirmed")
        XCTAssertTrue(findThisTitle.exists, "Backing out of search removed Find This Title")
    }

    // MARK: Saving the match

    func testSavingAfterAPickShowsThePickedTitleInTheLibrary() {
        openConfirm(Self.grinchUPC)
        pickGrinch()
        XCTAssertTrue(addToLibrary.waitForExistence(timeout: wait), "The confirm sheet isn't showing after the pick")

        addToLibrary.tap()

        XCTAssertTrue(confirmTitle.waitForNonExistence(timeout: wait), "Add to Library didn't close the confirm sheet")
        XCTAssertTrue(app.textFields["page.scanning.manualEntry.field"].waitForNonExistence(timeout: wait), "The scanner stayed up after Add")
        let card = app.buttons.matching(identifier: "page.library.card").matching(NSPredicate(format: "label CONTAINS %@", Self.pickedTitle)).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No library card with the picked title. Cards: \(cardLabels)")
        XCTAssertFalse(card.label.contains("Dr. Seuss"), "The library card shows the retail title, not the picked one: \(card.label)")
    }

    // MARK: Helpers

    private var confirmTitle: XCUIElement {
        app.staticTexts["page.confirm.title"]
    }

    private var titleNotConfirmedChip: XCUIElement {
        app.staticTexts["Title not confirmed"]
    }

    private var findThisTitle: XCUIElement {
        app.buttons["page.confirm.findTitle"]
    }

    private var notThisTitle: XCUIElement {
        app.buttons["page.confirm.notThis"]
    }

    private var addToLibrary: XCUIElement {
        app.buttons["page.confirm.add"]
    }

    private var searchField: XCUIElement {
        app.textFields["page.titleSearch.field"]
    }

    private var cardLabels: [String] {
        app.buttons.matching(identifier: "page.library.card").allElementsBoundByIndex.map(\.label)
    }

    private func formatSegment(_ name: String) -> XCUIElement {
        app.segmentedControls["page.confirm.format"].buttons[name]
    }

    /// A search result, whose label reads "<name>, <Movie|TV> · <year>".
    private func result(named name: String) -> XCUIElement {
        app.buttons.matching(identifier: "page.titleSearch.result")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "\(name),"))
            .firstMatch
    }

    /// Clears the search field with its Clear button, then types the text.
    private func searchFor(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let clear = app.buttons["page.titleSearch.clear"].firstMatch
        XCTAssertTrue(clear.waitForExistence(timeout: wait), "The pre-filled search has no Clear button", file: file, line: line)
        clear.tap()
        searchField.tapAndType(text, file: file, line: line)
    }

    /// Taps Find This Title, searches "grinch" and picks How the Grinch Stole Christmas (2000).
    private func pickGrinch(file: StaticString = #filePath, line: UInt = #line) {
        findThisTitle.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Find This Title didn't open the search", file: file, line: line)
        searchFor("grinch", file: file, line: line)
        let pick = result(named: Self.pickedTitle)
        XCTAssertTrue(pick.waitForExistence(timeout: wait), "Searching grinch showed no \(Self.pickedTitle)", file: file, line: line)
        if app.keyboards.firstMatch.exists, !pick.isHittable {
            app.swipeDown()
        }
        pick.tap()
    }

    private func goBack() {
        let back = app.buttons["BackButton"].firstMatch
        if back.exists {
            back.tap()
        } else {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
    }

    /// Opens the scanner from Library's + menu, looks up the barcode through
    /// manual entry and waits for the confirm sheet.
    private func openConfirm(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: wait), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let scan = app.collectionViews.buttons["Scan a Shelf"].firstMatch
        XCTAssertTrue(scan.waitForExistence(timeout: wait), "The + menu has no Scan a Shelf", file: file, line: line)
        scan.tap()

        let field = app.textFields["page.scanning.manualEntry.field"]
        XCTAssertTrue(field.waitForExistence(timeout: wait), "Manual entry field didn't appear", file: file, line: line)
        field.tapAndType(barcode, file: file, line: line)
        app.buttons["page.scanning.manualEntry.search"].tap()

        XCTAssertTrue(confirmTitle.waitForExistence(timeout: wait), "Confirm sheet didn't appear for \(barcode)", file: file, line: line)
    }
}
