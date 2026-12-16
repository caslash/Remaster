//
//  TitleSearchAddUITests.swift
//  RemasterUITests
//
//  Adding a title by search (RMSTR-17): picking a result from Library's
//  Search by Title opens "Your Copy", where the collector picks every format
//  in the case, picks the seasons for a TV show (RMSTR-79), and saves with no barcode and
//  the exact edition unknown. A title already owned in a picked format asks
//  before adding another copy.
//
//  The app launches with SIMULATED_SERVICES: an empty in-memory library, and
//  SimulatedTitleService answers "hoppers" (Hoppers, a 2026 movie) and
//  "wandavision" (WandaVision, a 2021 TV show) from ios/Mocks/Titles.bundle.
//
//  Format rows are found by identifier (page.confirmTitle.format.<case>) or,
//  if MultiPicker's row button doesn't carry the identifier through, by label.
//  On the detail screen each row is one element labelled "<row>, <value>",
//  except Formats, HDR and Packaging, whose identifier is on the value alone
//  (RMSTR-63: their label can carry an "Entered by you" caption).
//

import XCTest

@MainActor
final class TitleSearchAddUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // Show every card: the Library filter (RMSTR-19) is kept in UserDefaults across launches.
        app.launchArguments = ["SIMULATED_SERVICES", "-formatFilter", "All"]
        app.launch()
    }

    // MARK: Picking a result

    func testPickingAResultOpensYourCopyWithNothingPicked() {
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")

        XCTAssertEqual(confirmTitle.label, "Hoppers", "Your Copy shows the wrong title")
        XCTAssertTrue(app.staticTexts["Exact edition unknown"].exists, "Your Copy doesn't say the edition is unknown")
        XCTAssertTrue(app.staticTexts["No barcode"].exists, "Your Copy doesn't say there's no barcode")
        XCTAssertFalse(addButton.isEnabled, "Add to Library is enabled before any format is picked")
    }

    func testAMovieHasNoSeasonFields() {
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")

        XCTAssertFalse(seasonsLink.exists, "A movie has a Seasons row")
    }

    // MARK: Formats (AC 1 and 2)

    func testPickingAFormatEnablesAddToLibrary() {
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")

        format("bluray", label: "Blu-ray").tap()

        XCTAssertTrue(waitUntilEnabled(addButton), "Add to Library stayed disabled after picking Blu-ray")
    }

    func testUnpickingTheOnlyFormatDisablesAddAgain() {
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")
        let bluray = format("bluray", label: "Blu-ray")
        bluray.tap()
        XCTAssertTrue(waitUntilEnabled(addButton), "Add to Library stayed disabled after picking Blu-ray")

        bluray.tap()

        XCTAssertTrue(waitUntilDisabled(addButton), "Add to Library stayed enabled with no format picked")
    }

    func testSavingShowsTheBannerAndClosesTheSearch() {
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")
        format("bluray", label: "Blu-ray").tap()

        addButton.tap()

        XCTAssertTrue(banner.waitForExistence(timeout: 1), "No Added to Library banner within 1 s of Add")
        XCTAssertTrue(banner.label.contains("Added to Library"), "Banner label: \(banner.label)")
        XCTAssertTrue(banner.label.contains("Hoppers · Blu-ray"), "Banner label: \(banner.label)")
        XCTAssertTrue(searchField.waitForNonExistence(timeout: 5), "The search sheet stayed up after saving")
        XCTAssertTrue(confirmTitle.waitForNonExistence(timeout: 5), "Your Copy stayed up after saving")
    }

    func testAComboPackSavesEveryPickedFormat() {
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")
        format("bluray", label: "Blu-ray").tap()
        format("uhd", label: "4K UHD").tap()

        addButton.tap()

        XCTAssertTrue(banner.waitForExistence(timeout: 1), "No Added to Library banner within 1 s of Add")
        XCTAssertTrue(banner.label.contains("Hoppers · 4K UHD + Blu-ray"), "Banner label: \(banner.label)")
    }

    // MARK: Saved with the edition unknown (AC 3)

    func testTheSavedCopyShowsItsEditionAsUnknown() {
        addByTitleSearch(search: "hoppers", pick: "Hoppers, Movie · 2026", formats: [("bluray", "Blu-ray")])
        openDetail(titled: "Hoppers")

        XCTAssertEqual(detailRow("edition").label, "Edition, Unknown")
        XCTAssertEqual(detailRow("formats").label, "Blu-ray")
        XCTAssertTrue(detailRow("formats.enteredByYou").exists, "The formats picked when adding it aren't marked Entered by you")
        XCTAssertFalse(detailRow("upc").exists, "A copy added by title search shows a UPC")
        XCTAssertFalse(detailRow("seasons").exists, "A movie shows a Seasons row")
        XCTAssertTrue(app.staticTexts["Added by title search, so there's no barcode or edition details. Use Edit to fill in what you know."].exists, "No footer explaining the unknown edition")
    }

    // MARK: Seasons for a TV show (RMSTR-79)

    func testATVShowNeedsSeasonsBeforeAdding() {
        openYourCopy(search: "wandavision", pick: "WandaVision, TV · 2021")
        format("bluray", label: "Blu-ray").tap()

        XCTAssertTrue(seasonsLink.exists, "A TV show has no Seasons row")
        XCTAssertFalse(addButton.isEnabled, "Add to Library is enabled before any seasons are chosen")

        openSeasons()
        scope("specific").tap()
        XCTAssertTrue(season(1).waitForExistence(timeout: 5), "Specific seasons shows no grid")
        goBack()
        XCTAssertFalse(addButton.isEnabled, "Add to Library is enabled with Specific seasons but none picked")
    }

    func testTheSeasonsPickedShowOnTheSavedCopy() {
        openYourCopy(search: "wandavision", pick: "WandaVision, TV · 2021")
        format("bluray", label: "Blu-ray").tap()
        openSeasons()
        scope("specific").tap()
        XCTAssertTrue(season(1).waitForExistence(timeout: 5), "Specific seasons shows no grid")
        season(1).tap()
        goBack()
        XCTAssertTrue(waitUntilEnabled(addButton), "Add to Library is disabled with a season picked")
        addButton.tap()
        dismissBanner()

        openDetail(titled: "WandaVision")

        XCTAssertEqual(detailRow("seasons").label, "Seasons, Season 1")
        XCTAssertEqual(detailRow("edition").label, "Edition, Unknown")
    }

    func testCompleteSeriesShowsOnTheSavedCopy() {
        openYourCopy(search: "wandavision", pick: "WandaVision, TV · 2021")
        format("bluray", label: "Blu-ray").tap()
        openSeasons()
        scope("complete").tap()
        goBack()
        XCTAssertTrue(waitUntilEnabled(addButton), "Add to Library is disabled with Complete series chosen")
        addButton.tap()
        dismissBanner()

        openDetail(titled: "WandaVision")

        XCTAssertEqual(detailRow("seasons").label, "Seasons, Complete series")
    }

    // MARK: Already owned (AC 5)

    func testTheSameTitleInAnOwnedFormatAsksBeforeAdding() {
        addByTitleSearch(search: "hoppers", pick: "Hoppers, Movie · 2026", formats: [("bluray", "Blu-ray")])
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")
        format("bluray", label: "Blu-ray").tap()

        addButton.tap()

        XCTAssertTrue(addAnotherCopy.waitForExistence(timeout: 5), "No duplicate warning for a title owned in the same format")
        XCTAssertTrue(app.staticTexts["Already in your library"].exists, "Duplicate warning doesn't say Already in your library")
        XCTAssertFalse(banner.exists, "Banner shown for a copy that wasn't saved")
    }

    func testOnlyNewFormatsNamesTheFormatsOwned() {
        addByTitleSearch(search: "hoppers", pick: "Hoppers, Movie · 2026", formats: [("bluray", "Blu-ray")])
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")
        format("uhd", label: "4K UHD").tap()

        addButton.tap()

        XCTAssertTrue(addAnotherCopy.waitForExistence(timeout: 5), "No warning for a title owned in another format")
        XCTAssertTrue(app.staticTexts["You own this on Blu-ray"].exists, "Warning doesn't name the format owned")
        XCTAssertTrue(app.staticTexts["Add it as another copy?"].exists, "Warning is missing its message")
        XCTAssertEqual(addAnotherCopy.label, "Add as Another Copy")
    }

    func testCancellingTheWarningKeepsYourCopy() {
        addByTitleSearch(search: "hoppers", pick: "Hoppers, Movie · 2026", formats: [("bluray", "Blu-ray")])
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")
        format("bluray", label: "Blu-ray").tap()
        addButton.tap()
        XCTAssertTrue(addAnotherCopy.waitForExistence(timeout: 5), "No duplicate warning")

        cancelWarning()

        XCTAssertTrue(addAnotherCopy.waitForNonExistence(timeout: 5), "The warning stayed up after Cancel")
        XCTAssertTrue(confirmTitle.exists, "Your Copy closed after Cancel")
        XCTAssertFalse(banner.exists, "Banner shown after cancelling")
        XCTAssertTrue(addButton.isEnabled, "Add to Library stayed disabled after Cancel")
    }

    func testAddAnotherCopySavesIt() {
        addByTitleSearch(search: "hoppers", pick: "Hoppers, Movie · 2026", formats: [("bluray", "Blu-ray")])
        openYourCopy(search: "hoppers", pick: "Hoppers, Movie · 2026")
        format("bluray", label: "Blu-ray").tap()
        addButton.tap()
        XCTAssertTrue(addAnotherCopy.waitForExistence(timeout: 5), "No duplicate warning")

        addAnotherCopy.tap()

        XCTAssertTrue(banner.waitForExistence(timeout: 1), "No Added to Library banner within 1 s of Add Another Copy")
        XCTAssertTrue(banner.label.contains("Hoppers · Blu-ray"), "Banner label: \(banner.label)")
        XCTAssertTrue(confirmTitle.waitForNonExistence(timeout: 5), "Your Copy stayed up after Add Another Copy")
    }

    // MARK: Helpers

    private var searchField: XCUIElement {
        app.textFields["page.titleSearch.field"]
    }

    private var results: XCUIElementQuery {
        app.buttons.matching(identifier: "page.titleSearch.result")
    }

    /// The summary card's title, shared with the scan flow's confirm sheet.
    private var confirmTitle: XCUIElement {
        app.staticTexts["page.confirm.title"]
    }

    private var addButton: XCUIElement {
        app.buttons["page.confirmTitle.add"]
    }

    /// Your Copy's Seasons row, which opens the Seasons screen.
    private var seasonsLink: XCUIElement {
        app.buttons["page.confirmTitle.season.link"].firstMatch
    }

    /// A choice on the Seasons screen: "complete" or "specific".
    private func scope(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["page.chooseSeasons.scope.\(name)"].firstMatch
    }

    private func season(_ number: Int) -> XCUIElement {
        app.buttons["card.season.\(number)"].firstMatch
    }

    private func openSeasons(file: StaticString = #filePath, line: UInt = #line) {
        scrollAboveAddBar(seasonsLink, file: file, line: line)
        seasonsLink.tap()
        XCTAssertTrue(scope("complete").waitForExistence(timeout: 5), "The Seasons row didn't open the Seasons screen", file: file, line: line)
    }

    private func goBack(file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "Back didn't return to Your Copy", file: file, line: line)
    }

    /// The duplicate dialog's Add (Another / as Another) Copy. A dialog button
    /// with an identifier shows up twice in the tree, hence firstMatch.
    private var addAnotherCopy: XCUIElement {
        app.buttons["page.confirmTitle.duplicate.addCopy"].firstMatch
    }

    private var banner: XCUIElement {
        app.descendants(matching: .any)["banner.added"].firstMatch
    }

    /// A format row, by identifier or, failing that, by its label.
    private func format(_ caseName: String, label: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ OR (elementType == %d AND label == %@)",
                                  "page.confirmTitle.format.\(caseName)", XCUIElement.ElementType.button.rawValue, label))
            .firstMatch
    }

    private func detailRow(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["page.titleDetail.copySection.\(name)"].firstMatch
    }

    private func openSearchFromAddMenu(file: StaticString = #filePath, line: UInt = #line) {
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: 10), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let item = app.collectionViews.buttons["Search by Title"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "The + menu has no Search by Title", file: file, line: line)
        item.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: 5), "Search by Title didn't open the search", file: file, line: line)
    }

    /// Searches from Library's + menu and picks the result whose label is `pick`.
    private func openYourCopy(search query: String, pick: String, file: StaticString = #filePath, line: UInt = #line) {
        openSearchFromAddMenu(file: file, line: line)
        searchField.tapAndType(query, file: file, line: line)

        let result = results.matching(NSPredicate(format: "label == %@", pick)).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5), "No result \(pick). Results: \(results.allElementsBoundByIndex.map(\.label))", file: file, line: line)
        result.tap()

        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "Picking \(pick) didn't open Your Copy", file: file, line: line)
    }

    /// Adds the title by search with the given formats and clears the banner.
    private func addByTitleSearch(search query: String, pick: String, formats: [(caseName: String, label: String)], file: StaticString = #filePath, line: UInt = #line) {
        openYourCopy(search: query, pick: pick, file: file, line: line)
        for picked in formats {
            format(picked.caseName, label: picked.label).tap()
        }
        addButton.tap()
        dismissBanner(file: file, line: line)
    }

    private func dismissBanner(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(banner.waitForExistence(timeout: 5), "The title wasn't saved", file: file, line: line)
        banner.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: 5), "Banner didn't dismiss", file: file, line: line)
    }

    private func openDetail(titled title: String, file: StaticString = #filePath, line: UInt = #line) {
        let library = app.buttons.matching(NSPredicate(format: "identifier == 'tab.library' OR label == 'Library'")).firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: 10), "Library tab is missing", file: file, line: line)
        library.tap()

        let card = app.buttons.matching(identifier: "page.library.card").matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "No card for \(title)", file: file, line: line)
        card.tap()
        XCTAssertTrue(app.staticTexts["page.titleDetail.title"].waitForExistence(timeout: 5), "The \(title) card didn't open its details", file: file, line: line)
    }

    /// Scrolls the form until the element sits above the Add to Library bar. On
    /// iPhone Duo's outer screen the season fields start under the bar, and
    /// XCUITest only scrolls elements that are off screen, so a tap would land
    /// on the bar instead.
    private func scrollAboveAddBar(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(element.identifier) is missing", file: file, line: line)
        let form = app.collectionViews.firstMatch
        for _ in 0..<5 where element.frame.maxY > addButton.frame.minY {
            form.swipeUp(velocity: .slow)
        }
        XCTAssertLessThanOrEqual(element.frame.maxY, addButton.frame.minY, "\(element.identifier) is still under the Add to Library bar", file: file, line: line)
    }

    /// Cancels the duplicate warning: its Cancel button where there is one (an
    /// action sheet), otherwise a tap outside the popover.
    private func cancelWarning() {
        let cancel = app.buttons["page.confirmTitle.duplicate.cancel"].firstMatch
        if cancel.exists && cancel.isHittable {
            cancel.tap()
            return
        }

        let window = app.windows.firstMatch.frame
        let popover = app.popovers.firstMatch.frame
        let y = (popover.minY - window.minY) > (window.maxY - popover.maxY)
            ? (window.minY + popover.minY) / 2
            : (popover.maxY + window.maxY) / 2
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: window.midX - window.minX, dy: y - window.minY))
            .tap()
    }

    private func waitUntilEnabled(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: element)
        return XCTWaiter.wait(for: [enabled], timeout: timeout) == .completed
    }

    private func waitUntilDisabled(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let disabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == false"), object: element)
        return XCTWaiter.wait(for: [disabled], timeout: timeout) == .completed
    }
}
