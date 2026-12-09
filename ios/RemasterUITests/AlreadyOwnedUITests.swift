//
//  AlreadyOwnedUITests.swift
//  RemasterUITests
//
//  Scanning a disc I already own (RMSTR-73).
//  - The same barcode again: Add to Library opens the "Already in your library"
//    page (page.duplicate.*) with the saved copy's details and how many copies
//    have that barcode. Add Another Copy saves a second copy and shows the
//    banner; Cancel and Close save nothing and go back to the scanner.
//  - A different barcode for a title I own: the confirm sheet says which
//    formats I own it on (page.confirm.ownedOther.*) and its main action reads
//    "Add as Another Copy", which saves without asking again. If a copy with
//    the scanned barcode is also owned, the sheet keeps Add to Library so the
//    owned page still comes first.
//
//  The app launches with SIMULATED_SERVICES: an empty in-memory library.
//  Hoppers (043396648654) is a 4K + Blu-ray Dolby Vision steelbook whose
//  combo toggle starts on; the simulated title search answers "hoppers" with
//  the same TMDB title, which gives a copy of Hoppers with no barcode.
//
//  Each row on the owned page is one element labelled "<row>, <value>".
//

import XCTest

@MainActor
final class AlreadyOwnedUITests: XCTestCase {
    private var app: XCUIApplication!
    private let hoppers = "043396648654"

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["SIMULATED_SERVICES", "-formatFilter", "All"]
        app.launch()
    }

    // MARK: AC1: same barcode opens the page

    func testSameBarcodeOpensTheOwnedPage() {
        scanAndAdd(hoppers)

        openConfirm(hoppers)
        app.buttons["page.confirm.add"].tap()

        XCTAssertTrue(addCopyButton.waitForExistence(timeout: 5), "The same barcode didn't open the Already in your library page")
        XCTAssertTrue(app.staticTexts["Already in your library"].exists, "The page isn't titled Already in your library")
        XCTAssertFalse(app.popovers.firstMatch.exists, "The old duplicate dialog showed")
        XCTAssertFalse(app.sheets.firstMatch.exists, "The old duplicate dialog showed")
        XCTAssertFalse(banner.exists, "A banner showed though nothing was saved")
    }

    // MARK: AC2: the saved copy's details

    func testOwnedPageShowsTheSavedCopy() {
        scanAndAdd(hoppers)

        openOwnedPage(hoppers)

        XCTAssertTrue(app.staticTexts["UPC \(hoppers)"].firstMatch.exists, "The page doesn't show the scanned UPC")
        XCTAssertTrue(app.staticTexts["You own this edition"].exists, "The page doesn't say You own this edition")
        XCTAssertTrue(row("formats").label.contains("4K UHD + Blu-ray"), "Formats row: \(row("formats").label)")
        // RMSTR-75 AC 9: a steelbook is packaging, in its own row.
        XCTAssertTrue(row("packaging").label.contains("Steelbook"), "Packaging row: \(row("packaging").label)")
        XCTAssertTrue(row("dateAdded").exists, "The page doesn't show when the copy was added")
    }

    // MARK: AC3: the copy count

    func testOneCopyReadsOneCopy() {
        scanAndAdd(hoppers)

        openOwnedPage(hoppers)

        XCTAssertEqual(count.label, "1 copy with this barcode")
    }

    func testTwoCopiesReadTwoCopies() {
        scanAndAdd(hoppers)
        openOwnedPage(hoppers)
        addCopyButton.tap()
        dismissBanner()

        openOwnedPage(hoppers)

        XCTAssertEqual(count.label, "2 copies with this barcode")
    }

    // MARK: AC4: Add Another Copy

    func testAddAnotherCopySavesAndShowsTheBanner() {
        scanAndAdd(hoppers)
        openOwnedPage(hoppers)

        addCopyButton.tap()

        XCTAssertTrue(banner.waitForExistence(timeout: 1), "No Added to Library banner within 1 s of Add Another Copy")
        XCTAssertTrue(banner.label.contains("Added to Library"), "Banner label: \(banner.label)")
        XCTAssertTrue(addCopyButton.waitForNonExistence(timeout: 5), "The page stayed up after Add Another Copy")
        XCTAssertTrue(manualEntryField.waitForNonExistence(timeout: 5), "The scanner stayed up after Add Another Copy")
    }

    // MARK: AC5: Cancel and Close

    func testCancelSavesNothingAndReturnsToTheScanner() {
        scanAndAdd(hoppers)
        openOwnedPage(hoppers)

        app.buttons["page.duplicate.cancel"].tap()

        assertBackOnTheScannerWithNothingSaved()
    }

    func testCloseSavesNothingAndReturnsToTheScanner() {
        scanAndAdd(hoppers)
        openOwnedPage(hoppers)

        let close = app.buttons["page.duplicate.dismiss"].firstMatch
        XCTAssertTrue(close.exists, "The page has no Close")
        close.tap()

        assertBackOnTheScannerWithNothingSaved()
    }

    // MARK: AC6: a different barcode for a title I own

    func testOtherCopyOfTheTitleIsShownOnTheConfirmSheet() {
        addHoppersByTitleSearch()

        openConfirm(hoppers)

        let title = app.staticTexts["page.confirm.ownedOther.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "The confirm sheet doesn't say I own the title on another copy")
        XCTAssertEqual(title.label, "You own Hoppers on another copy")
        let formats = app.staticTexts["page.confirm.ownedOther.formats"]
        XCTAssertTrue(formats.label.hasPrefix("Blu-ray. "), "Formats line: \(formats.label)")
        XCTAssertEqual(app.buttons["page.confirm.add"].label, "Add as Another Copy")
    }

    func testAddAsAnotherCopySavesWithoutAsking() {
        addHoppersByTitleSearch()
        openConfirm(hoppers)

        app.buttons["page.confirm.add"].tap()

        XCTAssertTrue(banner.waitForExistence(timeout: 1), "No Added to Library banner within 1 s of Add as Another Copy")
        XCTAssertFalse(addCopyButton.exists, "Add as Another Copy opened the owned page")
        XCTAssertFalse(app.staticTexts["You own this on Blu-ray"].exists, "Add as Another Copy still asked in a dialog")
    }

    func testTitleIOwnOnlyOnThisBarcodeShowsNoCard() {
        scanAndAdd(hoppers)

        openConfirm(hoppers)

        XCTAssertFalse(app.staticTexts["page.confirm.ownedOther.title"].exists, "The same disc is called another copy")
        XCTAssertEqual(app.buttons["page.confirm.add"].label, "Add to Library")
    }

    func testOwnedBarcodeStillOpensThePageWhenAnotherCopyIsOwned() {
        addHoppersByTitleSearch()
        scanAndAdd(hoppers, expectingLabel: "Add as Another Copy")

        openConfirm(hoppers)
        XCTAssertTrue(app.staticTexts["page.confirm.ownedOther.title"].exists, "The title-search copy isn't shown as another copy")
        XCTAssertEqual(app.buttons["page.confirm.add"].label, "Add to Library", "Owning this barcode should keep the normal check")

        app.buttons["page.confirm.add"].tap()

        XCTAssertTrue(addCopyButton.waitForExistence(timeout: 5), "The owned barcode didn't open the Already in your library page")
    }

    func testTitleINeverOwnedShowsNoCard() {
        addHoppersByTitleSearch()

        openConfirm("786936900378")

        XCTAssertFalse(app.staticTexts["page.confirm.ownedOther.title"].exists, "WandaVision is shown as owned on another copy")
        XCTAssertEqual(app.buttons["page.confirm.add"].label, "Add to Library")
    }

    // MARK: Helpers

    private var banner: XCUIElement {
        app.descendants(matching: .any)["banner.added"].firstMatch
    }

    private var manualEntryField: XCUIElement {
        app.textFields["page.scanning.manualEntry.field"]
    }

    private var addCopyButton: XCUIElement {
        app.buttons["page.duplicate.addCopy"]
    }

    private var count: XCUIElement {
        app.staticTexts["page.duplicate.count"]
    }

    private func row(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["page.duplicate.\(name)"].firstMatch
    }

    private func assertBackOnTheScannerWithNothingSaved(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(addCopyButton.waitForNonExistence(timeout: 5), "The page stayed up", file: file, line: line)
        XCTAssertTrue(app.staticTexts["page.confirm.title"].waitForNonExistence(timeout: 5), "The confirm sheet stayed up", file: file, line: line)
        XCTAssertTrue(manualEntryField.waitForExistence(timeout: 5), "Not back on the scanner", file: file, line: line)
        XCTAssertFalse(banner.exists, "A banner showed though nothing was saved", file: file, line: line)

        // Still one copy: the same barcode again reads "1 copy".
        manualEntryField.tapAndType(hoppers, file: file, line: line)
        app.buttons["page.scanning.manualEntry.search"].tap()
        XCTAssertTrue(app.staticTexts["page.confirm.title"].waitForExistence(timeout: 5), "Confirm sheet didn't appear", file: file, line: line)
        app.buttons["page.confirm.add"].tap()
        XCTAssertTrue(count.waitForExistence(timeout: 5), "The owned page didn't open", file: file, line: line)
        XCTAssertEqual(count.label, "1 copy with this barcode", "A copy was saved", file: file, line: line)
    }

    private func dismissBanner(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(banner.waitForExistence(timeout: 5), "Nothing was saved", file: file, line: line)
        banner.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: 5), "Banner didn't dismiss", file: file, line: line)
    }

    /// Opens the scanner from Library's + menu, looks up the barcode and waits for the confirm sheet.
    private func openConfirm(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: 10), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let scan = app.collectionViews.buttons["Scan a Shelf"].firstMatch
        XCTAssertTrue(scan.waitForExistence(timeout: 5), "The + menu has no Scan a Shelf", file: file, line: line)
        scan.tap()

        XCTAssertTrue(manualEntryField.waitForExistence(timeout: 5), "Manual entry field didn't appear", file: file, line: line)
        manualEntryField.tapAndType(barcode, file: file, line: line)
        app.buttons["page.scanning.manualEntry.search"].tap()

        XCTAssertTrue(app.staticTexts["page.confirm.title"].waitForExistence(timeout: 5), "Confirm sheet didn't appear", file: file, line: line)
    }

    /// Looks up the barcode again and taps Add to Library, which opens the owned page.
    private func openOwnedPage(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        openConfirm(barcode, file: file, line: line)
        app.buttons["page.confirm.add"].tap()
        XCTAssertTrue(addCopyButton.waitForExistence(timeout: 5), "The owned page didn't open", file: file, line: line)
    }

    /// Saves the disc with its default formats through the scanner and clears the banner.
    private func scanAndAdd(_ barcode: String, expectingLabel label: String = "Add to Library", file: StaticString = #filePath, line: UInt = #line) {
        openConfirm(barcode, file: file, line: line)
        let add = app.buttons["page.confirm.add"]
        XCTAssertEqual(add.label, label, file: file, line: line)
        add.tap()
        dismissBanner(file: file, line: line)
    }

    /// Adds Hoppers on Blu-ray by title search, so it's owned with no barcode.
    private func addHoppersByTitleSearch(file: StaticString = #filePath, line: UInt = #line) {
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: 10), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let item = app.collectionViews.buttons["Search by Title"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), "The + menu has no Search by Title", file: file, line: line)
        item.tap()

        let field = app.textFields["page.titleSearch.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Search by Title didn't open the search", file: file, line: line)
        field.tapAndType("hoppers", file: file, line: line)
        let result = app.buttons.matching(identifier: "page.titleSearch.result")
            .matching(NSPredicate(format: "label == %@", "Hoppers, Movie · 2026")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5), "No Hoppers result", file: file, line: line)
        result.tap()

        let add = app.buttons["page.confirmTitle.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "Picking Hoppers didn't open Your Copy", file: file, line: line)
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ OR (elementType == %d AND label == %@)",
                                  "page.confirmTitle.format.bluray", XCUIElement.ElementType.button.rawValue, "Blu-ray"))
            .firstMatch.tap()
        add.tap()
        dismissBanner(file: file, line: line)
    }
}
