//
//  MatchUnmatchedDiscUITests.swift
//  RemasterUITests
//
//  Matching a scanned disc whose title couldn't be identified (RMSTR-74), from
//  the confirm sheet: "Find This Title" opens the search pre-filled with the
//  disc's retail title, and picking a result returns to the sheet showing that
//  title, with the disc's own details unchanged.
//
//  And from the library: a saved disc with no title says "Title not confirmed"
//  on its detail page and offers Find This Title, and a pick attaches the
//  title, shown straight away on the page and in the grid. Whether the match
//  survives a relaunch can't be checked here (the simulated store is in
//  memory); LibraryServiceTests covers the save.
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
        // Show every card: the Library filter (RMSTR-19) is kept in UserDefaults across launches.
        app.launchArguments = ["SIMULATED_SERVICES", "-formatFilter", "All"]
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

    // MARK: From the library

    func testAnUnmatchedSavedDiscOffersFindThisTitle() {
        save(Self.grinchUPC)
        openDetail(titled: "Grinch")

        XCTAssertTrue(titleNotConfirmedChip.waitForExistence(timeout: wait), "The detail page doesn't say the title couldn't be confirmed")
        XCTAssertTrue(libraryFindThisTitle.exists, "No Find This Title on an unmatched saved disc")
    }

    func testAMatchedSavedDiscDoesNotOfferFindThisTitle() {
        save("043396648654")
        openDetail(titled: "Hoppers")

        XCTAssertFalse(titleNotConfirmedChip.exists, "A matched disc's detail page says Title not confirmed")
        XCTAssertFalse(libraryFindThisTitle.exists, "A matched disc's detail page offers Find This Title")
    }

    func testACopyAddedByTitleSearchDoesNotOfferFindThisTitle() {
        addHoppersByTitleSearch()
        openDetail(titled: "Hoppers")

        XCTAssertFalse(titleNotConfirmedChip.exists, "A copy added by title search says Title not confirmed, though it has a title")
        XCTAssertFalse(libraryFindThisTitle.exists, "A copy added by title search offers Find This Title")
    }

    func testFindThisTitleFromTheLibraryPrefillsTheRetailTitle() {
        save(Self.grinchUPC)
        openDetail(titled: "Grinch")
        XCTAssertTrue(libraryFindThisTitle.waitForExistence(timeout: wait), "No Find This Title on an unmatched saved disc")

        libraryFindThisTitle.tap()

        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Find This Title didn't open the search")
        XCTAssertEqual(searchField.value as? String, Self.retailTitle, "The search isn't pre-filled with the disc's retail title")
        XCTAssertTrue(app.staticTexts["We found this disc, not its title"].exists, "The search doesn't show the unmatched-disc card")
    }

    func testPickingAResultFromTheLibraryAttachesTheTitle() {
        save(Self.grinchUPC)
        openDetail(titled: "Grinch")
        pickGrinch(from: libraryFindThisTitle)

        XCTAssertTrue(searchField.waitForNonExistence(timeout: wait), "Picking a result didn't go back to the detail page")
        XCTAssertTrue(detailTitle.waitForExistence(timeout: wait), "The detail page isn't showing after the pick")
        XCTAssertEqual(detailTitle.label, Self.pickedTitle, "The detail page doesn't show the picked title's name")
        XCTAssertFalse(titleNotConfirmedChip.exists, "The detail page still says Title not confirmed after a pick")
        XCTAssertFalse(libraryFindThisTitle.exists, "The detail page still offers Find This Title after a pick")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Movie'")).firstMatch.exists, "The detail page doesn't show the picked title's kind")
    }

    func testAPickFromTheLibraryLeavesTheDiscsDetails() {
        save(Self.grinchUPC)
        openDetail(titled: "Grinch")
        pickGrinch(from: libraryFindThisTitle)
        XCTAssertTrue(detailTitle.waitForExistence(timeout: wait), "The detail page isn't showing after the pick")

        XCTAssertEqual(detailRow("edition").label, "Edition, Anniversary", "The pick changed the disc's edition")
        XCTAssertEqual(detailRow("formats").label, "Formats, 4K UHD", "The pick changed the formats owned")
        XCTAssertEqual(detailRow("upc").label, "UPC, \(Self.grinchUPC)", "The pick changed the disc's barcode")
    }

    func testTheGridShowsThePickedTitleAfterAMatch() {
        save(Self.grinchUPC)
        openDetail(titled: "Grinch")
        pickGrinch(from: libraryFindThisTitle)
        XCTAssertTrue(detailTitle.waitForExistence(timeout: wait), "The detail page isn't showing after the pick")

        // On iPhone the grid is behind the detail page; on iPhone Duo's inner
        // screen it's beside it.
        let picked = card(titled: Self.pickedTitle)
        if !picked.exists {
            goBack()
        }

        XCTAssertTrue(picked.waitForExistence(timeout: wait), "No library card with the picked title. Cards: \(cardLabels)")
        XCTAssertFalse(picked.label.contains("Dr. Seuss"), "The library card shows the retail title, not the picked one: \(picked.label)")
        XCTAssertEqual(cardLabels.count, 1, "The match added or removed a card. Cards: \(cardLabels)")
    }

    func testBackingOutOfSearchFromTheLibraryChangesNothing() {
        save(Self.grinchUPC)
        openDetail(titled: "Grinch")
        XCTAssertTrue(libraryFindThisTitle.waitForExistence(timeout: wait), "No Find This Title on an unmatched saved disc")
        libraryFindThisTitle.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Find This Title didn't open the search")
        searchFor("grinch")
        XCTAssertTrue(result(named: Self.pickedTitle).waitForExistence(timeout: wait), "Searching grinch showed no results")

        goBack()

        XCTAssertTrue(searchField.waitForNonExistence(timeout: wait), "Back didn't leave the search")
        XCTAssertTrue(detailTitle.waitForExistence(timeout: wait), "Back didn't return to the detail page")
        XCTAssertEqual(detailTitle.label, Self.retailTitle, "Backing out of search changed the title")
        XCTAssertTrue(titleNotConfirmedChip.exists, "Backing out of search cleared Title not confirmed")
        XCTAssertTrue(libraryFindThisTitle.exists, "Backing out of search removed Find This Title")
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

    /// The detail page's Find This Title, by identifier or, failing that, by
    /// its label.
    private var libraryFindThisTitle: XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'page.titleDetail.findTitle' OR label == 'Find This Title'")).firstMatch
    }

    private var detailTitle: XCUIElement {
        app.staticTexts["page.titleDetail.title"]
    }

    private func detailRow(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["page.titleDetail.copySection.\(name)"].firstMatch
    }

    private func card(titled title: String) -> XCUIElement {
        app.buttons.matching(identifier: "page.library.card").matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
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

    /// Clears the search field with its Clear button if it has text, then
    /// types the text. Whether the field is pre-filled is checked by the
    /// pre-fill tests, so a pick test still reaches the pick without it.
    private func searchFor(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let clear = app.buttons["page.titleSearch.clear"].firstMatch
        if clear.waitForExistence(timeout: 2) {
            clear.tap()
        }
        searchField.tapAndType(text, file: file, line: line)
        XCTAssertEqual(searchField.value as? String, text, "The search field doesn't hold just the typed text", file: file, line: line)
    }

    /// Taps Find This Title (the confirm sheet's unless another is given),
    /// searches "grinch" and picks How the Grinch Stole Christmas (2000).
    private func pickGrinch(from button: XCUIElement? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let button = button ?? findThisTitle
        XCTAssertTrue(button.waitForExistence(timeout: wait), "No Find This Title", file: file, line: line)
        button.tap()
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

    private var banner: XCUIElement {
        app.descendants(matching: .any)["banner.added"].firstMatch
    }

    private func dismissBanner(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(banner.waitForExistence(timeout: wait), "The disc wasn't saved", file: file, line: line)
        banner.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: wait), "Banner didn't dismiss", file: file, line: line)
    }

    /// Saves the disc through the scanner as it is and clears the banner.
    private func save(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        openConfirm(barcode, file: file, line: line)
        addToLibrary.tap()
        dismissBanner(file: file, line: line)
    }

    /// Adds Hoppers on Blu-ray from Library's Search by Title, as
    /// TitleSearchAddUITests does, and clears the banner.
    private func addHoppersByTitleSearch(file: StaticString = #filePath, line: UInt = #line) {
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: wait), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let search = app.collectionViews.buttons["Search by Title"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: wait), "The + menu has no Search by Title", file: file, line: line)
        search.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Search by Title didn't open the search", file: file, line: line)
        searchField.tapAndType("hoppers", file: file, line: line)

        let hoppers = result(named: "Hoppers")
        XCTAssertTrue(hoppers.waitForExistence(timeout: wait), "Searching hoppers showed no Hoppers", file: file, line: line)
        hoppers.tap()

        let bluray = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'page.confirmTitle.format.bluray' OR (elementType == %d AND label == 'Blu-ray')",
                                  XCUIElement.ElementType.button.rawValue))
            .firstMatch
        XCTAssertTrue(bluray.waitForExistence(timeout: wait), "Your Copy has no Blu-ray row", file: file, line: line)
        bluray.tap()
        app.buttons["page.confirmTitle.add"].tap()
        dismissBanner(file: file, line: line)
    }

    private func openDetail(titled title: String, file: StaticString = #filePath, line: UInt = #line) {
        let card = card(titled: title)
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for \(title). Cards: \(cardLabels)", file: file, line: line)
        card.tap()
        XCTAssertTrue(detailTitle.waitForExistence(timeout: wait), "Tapping the \(title) card didn't open its details", file: file, line: line)
    }
}
