//
//  FailedScanSearchUITests.swift
//  RemasterUITests
//
//  A way forward when a barcode isn't recognised (RMSTR-48): a lookup that
//  comes back not found offers Search by Title, the search opens in its
//  "Barcode not found" mode, and the copy saved from "Your Copy" keeps the
//  barcode, with its edition still unknown.
//
//  The app launches with SIMULATED_SERVICES: an empty in-memory library,
//  SimulatedBarcodeService answers 404 with not found, and SimulatedTitleService
//  answers "hoppers" (Hoppers, a 2026 movie). The camera scanner isn't
//  supported in the Simulator, so each test types the barcode into manual
//  entry, whose not-found alert (amended 2026-12-04) carries Search by Title.
//  The camera's own alert is checked on a device.
//

import XCTest

@MainActor
final class FailedScanSearchUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // Show every card: the Library filter (RMSTR-19) is kept in UserDefaults across launches.
        app.launchArguments = ["SIMULATED_SERVICES", "-formatFilter", "All"]
        app.launch()
    }

    // MARK: AC1: not found offers Search by Title

    func testNotFoundOffersSearchByTitleAndNoRetry() {
        lookUp(notFoundBarcode)

        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Not found raised no alert")
        XCTAssertTrue(alert.staticTexts["We don't know this barcode yet"].exists, "The alert has the wrong title")
        XCTAssertTrue(searchByTitle.exists, "The not-found alert doesn't offer Search by Title")
        XCTAssertTrue(app.buttons["page.scanning.manualEntry.alert.ok"].firstMatch.exists, "The not-found alert has no OK")
        XCTAssertFalse(alert.buttons["Retry"].exists, "Not found offers Retry, which can't help")
    }

    // MARK: AC2: the search keeps the barcode

    func testSearchByTitleOpensTheBarcodeNotFoundSearch() {
        openSearchFromNotFound()

        XCTAssertTrue(app.staticTexts["We don't know this barcode yet"].exists, "The search has no unmatched-barcode card")
        let upc = app.staticTexts["page.titleSearch.upc"]
        XCTAssertTrue(upc.exists, "The card has no barcode line")
        XCTAssertTrue(upc.label.hasPrefix("UPC \(notFoundBarcode)"), "The card names the wrong barcode: \(upc.label)")
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5), "The alert stayed up over the search")
    }

    func testYourCopySaysTheBarcodeIsKept() {
        openYourCopyFromNotFound()

        let footer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "We'll keep barcode \(notFoundBarcode) with your copy")).firstMatch
        XCTAssertTrue(footer.exists, "Your Copy doesn't say the barcode is kept")
        XCTAssertFalse(app.staticTexts["There's no barcode, so the exact edition stays unknown. Your copy is saved only on this iPhone."].exists, "Your Copy says there's no barcode")
    }

    // The summary card at the top of Your Copy says "No barcode" for a title search
    // add; with a barcode kept it shouldn't.
    func testYourCopyCardDoesNotSayNoBarcode() {
        openYourCopyFromNotFound()

        XCTAssertTrue(app.staticTexts["Exact edition unknown"].exists, "Your Copy doesn't say the edition is unknown")
        XCTAssertFalse(app.staticTexts["No barcode"].exists, "Your Copy's card says No barcode, but the barcode is being kept")
    }

    func testTheSavedCopyKeepsTheBarcodeWithItsEditionUnknown() {
        openYourCopyFromNotFound()
        format("bluray", label: "Blu-ray").tap()
        XCTAssertTrue(waitUntilEnabled(addButton), "Add to Library stayed disabled after picking Blu-ray")
        addButton.tap()
        dismissBanner()

        openDetail(titled: "Hoppers")

        XCTAssertEqual(detailRow("upc").label, "UPC, \(notFoundBarcode)")
        XCTAssertEqual(detailRow("edition").label, "Edition, Unknown")
        XCTAssertEqual(detailRow("formats").label, "Blu-ray")
        XCTAssertTrue(app.staticTexts["We don't know this barcode's edition yet, so there are no edition details. Use Edit to fill in what you know."].exists, "No footer explaining the barcode's unknown edition")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Added by title search, so there's no barcode")).firstMatch.exists, "The footer says there's no barcode")
    }

    // Backing out of the search returns to manual entry with the barcode still typed.
    func testBackingOutOfTheSearchReturnsToManualEntry() {
        openSearchFromNotFound()

        let back = app.buttons.matching(NSPredicate(format: "identifier == 'BackButton' OR label == 'Back'")).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5), "The search has no Back")
        back.tap()

        XCTAssertTrue(searchField.waitForNonExistence(timeout: 5), "The search stayed up after Back")
        XCTAssertTrue(manualEntryField.waitForExistence(timeout: 5), "Back didn't return to manual entry")
        XCTAssertFalse(alert.waitForExistence(timeout: 1.5), "The not-found alert came back after Back")
    }

    // MARK: Helpers

    /// SimulatedBarcodeService answers this barcode with not found.
    private let notFoundBarcode = "404"

    private var manualEntryField: XCUIElement {
        app.textFields["page.scanning.manualEntry.field"]
    }

    private var manualEntrySearch: XCUIElement {
        app.buttons["page.scanning.manualEntry.search"]
    }

    private var alert: XCUIElement {
        app.alerts.firstMatch
    }

    /// An alert button with an identifier shows up twice in the tree.
    private var searchByTitle: XCUIElement {
        app.buttons["page.scanning.manualEntry.alert.searchByTitle"].firstMatch
    }

    private var searchField: XCUIElement {
        app.textFields["page.titleSearch.field"]
    }

    private var results: XCUIElementQuery {
        app.buttons.matching(identifier: "page.titleSearch.result")
    }

    private var addButton: XCUIElement {
        app.buttons["page.confirmTitle.add"]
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

    private func lookUp(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        // Library's + is a menu: Scan a Shelf or Search by Title. Matched by label,
        // "Add new" or the plain + image's "Add".
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: 10), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let scan = app.collectionViews.buttons["Scan a Shelf"].firstMatch
        XCTAssertTrue(scan.waitForExistence(timeout: 5), "The + menu has no Scan a Shelf", file: file, line: line)
        scan.tap()

        XCTAssertTrue(manualEntryField.waitForExistence(timeout: 5), "Manual entry field didn't appear", file: file, line: line)
        manualEntryField.tapAndType(barcode, file: file, line: line)
        manualEntrySearch.tap()
    }

    private func openSearchFromNotFound(file: StaticString = #filePath, line: UInt = #line) {
        lookUp(notFoundBarcode, file: file, line: line)
        XCTAssertTrue(searchByTitle.waitForExistence(timeout: 5), "The not-found alert doesn't offer Search by Title", file: file, line: line)
        searchByTitle.tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: 5), "Search by Title didn't open the search", file: file, line: line)
    }

    private func openYourCopyFromNotFound(file: StaticString = #filePath, line: UInt = #line) {
        openSearchFromNotFound(file: file, line: line)
        searchField.tapAndType("hoppers", file: file, line: line)

        let pick = "Hoppers, Movie · 2026"
        let result = results.matching(NSPredicate(format: "label == %@", pick)).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5), "No result \(pick). Results: \(results.allElementsBoundByIndex.map(\.label))", file: file, line: line)
        result.tap()

        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "Picking \(pick) didn't open Your Copy", file: file, line: line)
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

    private func waitUntilEnabled(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: element)
        return XCTWaiter.wait(for: [enabled], timeout: timeout) == .completed
    }
}
