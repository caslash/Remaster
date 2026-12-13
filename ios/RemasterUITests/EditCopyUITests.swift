//
//  EditCopyUITests.swift
//  RemasterUITests
//
//  Filling in a copy's details from its Edit Copy sheet (RMSTR-63):
//  - AC 4: a field I filled in is marked "Entered by you" in text, in the
//    sheet's section footer (as soon as it's picked) and under its row on the
//    title page (once saved), apart from the source value.
//  - AC 5: Clear My Edit puts the field back to the scan's value, or Unknown
//    when there's none, and the mark goes with it.
//
//  The app launches with SIMULATED_SERVICES (an empty in-memory library):
//  - WandaVision (786936900378) is scanned: 4K UHD, HDR10, steelbook +
//    memorabilia, so its packaging reads "Steelbook, Memorabilia".
//  - Hoppers is added by title search (SimulatedTitleService's "hoppers") with
//    Blu-ray: no edition, so its formats count as the user's from the start.
//
//  The sheet is a Form, which only creates the rows on screen; Packaging and
//  its footer sit below the fold, so the form is scrolled to them first.
//  Footers are matched by their text, which is what the criteria are about.
//  The Clear My Edit rows are found by their identifiers
//  (page.editCopy.<field>.clear).
//  Picker rows are MultiPicker buttons, found by their label.
//

import XCTest

@MainActor
final class EditCopyUITests: XCTestCase {
    private var app: XCUIApplication!

    /// How long any step may take (see LibraryUITests for why it's generous).
    private let wait: TimeInterval = 15

    private static let wandaVision = "786936900378"
    private static let enteredByYou = "Entered by you."
    private static let packagingHint = "Standard case means no steelbook, slipcover or memorabilia."

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // Show every card: the Library filter (RMSTR-19) is kept in UserDefaults across launches.
        app.launchArguments = ["SIMULATED_SERVICES", "-formatFilter", "All"]
        app.launch()
    }

    // MARK: AC 4: marked "Entered by you" in the sheet and on the title page

    func testPickingPackagingMarksItInTheSheetWithTheScansValue() {
        save(Self.wandaVision)
        openDetail(titled: "WandaVision")
        openEditSheet()

        let hint = footer(containing: Self.packagingHint)
        scrollTo(hint)
        XCTAssertTrue(hint.exists, "An unedited packaging footer isn't the plain hint")
        XCTAssertFalse(footer(containing: Self.enteredByYou).exists, "A footer is marked Entered by you before anything was picked")

        pick("Slipcover")

        let marked = footer(containing: "From the scan: Steelbook, Memorabilia.")
        XCTAssertTrue(marked.waitForExistence(timeout: wait), "Picking didn't show the scan's packaging in the footer")
        XCTAssertTrue(marked.label.contains(Self.enteredByYou), "The packaging footer isn't marked Entered by you: \(marked.label)")
        XCTAssertTrue(clearButton("packaging").exists, "No Clear My Edit for the edited packaging")
        XCTAssertFalse(clearButton("formats").exists, "Clear My Edit shows for formats nobody changed")
    }

    func testASavedEditIsMarkedOnItsRowOnly() {
        save(Self.wandaVision)
        openDetail(titled: "WandaVision")
        openEditSheet()

        pick("Slipcover")
        save()

        XCTAssertTrue(caption("packaging").waitForExistence(timeout: wait), "The edited Packaging row isn't marked Entered by you")
        XCTAssertEqual(caption("packaging").label, "Entered by you")
        XCTAssertEqual(detailRow("packaging").label, "Steelbook, Memorabilia, Slipcover")
        XCTAssertFalse(caption("formats").exists, "Formats are marked although only packaging was edited")
        XCTAssertFalse(caption("hdrFormats").exists, "HDR is marked although only packaging was edited")
    }

    func testPickingTheScansValueAgainRemovesTheMark() {
        save(Self.wandaVision)
        openDetail(titled: "WandaVision")
        openEditSheet()

        pick("Slipcover")
        XCTAssertTrue(footer(containing: Self.enteredByYou).waitForExistence(timeout: wait), "Picking didn't mark the packaging")

        pick("Slipcover")

        XCTAssertTrue(footer(containing: Self.enteredByYou).waitForNonExistence(timeout: wait), "The mark stayed after going back to the scan's value")
        XCTAssertTrue(footer(containing: Self.packagingHint).exists, "The packaging footer didn't go back to the plain hint")
    }

    func testATitleSearchCopysFormatsAreMarkedFromTheStart() {
        addHoppersByTitleSearch()
        openDetail(titled: "Hoppers")

        XCTAssertTrue(caption("formats").waitForExistence(timeout: wait), "The formats picked when adding it aren't marked")
        XCTAssertFalse(caption("packaging").exists, "Packaging is marked before anything was filled in")

        openEditSheet()
        let formatsFooter = footer(containing: "You picked these when you added it.")
        XCTAssertTrue(formatsFooter.waitForExistence(timeout: wait), "No formats footer for a title-search copy")
        XCTAssertTrue(formatsFooter.label.contains(Self.enteredByYou), "The formats footer isn't marked Entered by you: \(formatsFooter.label)")
        XCTAssertFalse(clearButton("formats").exists, "A title-search copy's formats offer Clear My Edit")
    }

    // MARK: AC 5: Clear My Edit

    func testClearingPutsThePackagingBackToTheScansValue() {
        save(Self.wandaVision)
        openDetail(titled: "WandaVision")
        openEditSheet()
        pick("Slipcover")
        save()
        XCTAssertTrue(caption("packaging").waitForExistence(timeout: wait), "The test needs a saved packaging edit")

        openEditSheet()
        let clear = clearButton("packaging")
        scrollTo(clear)
        clear.tap()

        XCTAssertTrue(clear.waitForNonExistence(timeout: wait), "Clear My Edit stayed after clearing")
        XCTAssertTrue(footer(containing: Self.packagingHint).exists, "The packaging footer didn't go back to the plain hint")
        save()

        XCTAssertTrue(caption("packaging").waitForNonExistence(timeout: wait), "The Packaging row is still marked after clearing")
        XCTAssertEqual(detailRow("packaging").label, "Steelbook, Memorabilia", "Clearing didn't go back to the scan's packaging")
    }

    func testClearingATitleSearchCopysPackagingGoesBackToUnknown() {
        addHoppersByTitleSearch()
        openDetail(titled: "Hoppers")
        openEditSheet()

        pick("Standard case")
        let marked = footer(containing: "There's no scanned value, so clearing it goes back to Unknown.")
        scrollTo(marked)
        XCTAssertTrue(marked.exists, "No footer for packaging filled in on a copy with no scan")
        XCTAssertTrue(marked.label.contains(Self.enteredByYou), "The packaging footer isn't marked Entered by you: \(marked.label)")

        let clear = clearButton("packaging")
        scrollTo(clear)
        clear.tap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: wait), "Clear My Edit stayed after clearing")
        save()

        XCTAssertEqual(detailRow("packaging").label, "Unknown", "Clearing a title-search copy's packaging didn't go back to Unknown")
        XCTAssertFalse(caption("packaging").exists, "The Packaging row is still marked after clearing")
    }

    // MARK: Helpers

    private func detailRow(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["page.titleDetail.copySection.\(name)"].firstMatch
    }

    /// A row's "Entered by you" caption. Its pencil is a separate element with
    /// the same identifier, so the caption is found among the texts.
    private func caption(_ row: String) -> XCUIElement {
        app.staticTexts["page.titleDetail.copySection.\(row).enteredByYou"].firstMatch
    }

    private func footer(containing text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func clearButton(_ field: String) -> XCUIElement {
        app.buttons["page.editCopy.\(field).clear"].firstMatch
    }

    private var editSheetClose: XCUIElement {
        app.buttons["page.editCopy.dismiss"].firstMatch
    }

    /// Scrolls the sheet's form until the element is on screen and can be tapped.
    private func scrollTo(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            app.collectionViews.firstMatch.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(element.exists && element.isHittable, "\(element) never came on screen", file: file, line: line)
    }

    /// Taps a picker row in the sheet by its label.
    private func pick(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let row = app.collectionViews.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
        scrollTo(row, file: file, line: line)
        row.tap()
    }

    /// Opens the first copy's Edit Copy sheet.
    private func openEditSheet(file: StaticString = #filePath, line: UInt = #line) {
        let edit = app.buttons.matching(identifier: "page.titleDetail.copySection.edit").firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: wait), "No Edit button on the title page", file: file, line: line)
        edit.tap()
        XCTAssertTrue(editSheetClose.waitForExistence(timeout: wait), "Edit didn't open the Edit Copy sheet", file: file, line: line)
    }

    /// Saves the sheet and waits for it to close.
    private func save(file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["page.editCopy.save"].firstMatch.tap()
        XCTAssertTrue(editSheetClose.waitForNonExistence(timeout: wait), "Save didn't close the Edit Copy sheet", file: file, line: line)
    }

    private func openDetail(titled title: String, file: StaticString = #filePath, line: UInt = #line) {
        let library = app.buttons.matching(NSPredicate(format: "identifier == 'tab.library' OR label == 'Library'")).firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: wait), "Library tab is missing", file: file, line: line)
        library.tap()

        let card = app.buttons.matching(identifier: "page.library.card").matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for \(title)", file: file, line: line)
        card.tap()
        XCTAssertTrue(app.staticTexts["page.titleDetail.title"].waitForExistence(timeout: wait), "The \(title) card didn't open its details", file: file, line: line)
    }

    private var banner: XCUIElement {
        app.descendants(matching: .any)["banner.added"].firstMatch
    }

    private func dismissBanner(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(banner.waitForExistence(timeout: wait), "The copy wasn't saved", file: file, line: line)
        banner.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: wait), "Banner didn't dismiss", file: file, line: line)
    }

    /// Opens Library's + menu and picks one of its items.
    private func openAddMenuItem(_ item: String, file: StaticString = #filePath, line: UInt = #line) {
        let addNew = app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
        XCTAssertTrue(addNew.waitForExistence(timeout: wait), "Library's + button didn't appear", file: file, line: line)
        addNew.tap()
        let menuItem = app.collectionViews.buttons[item].firstMatch
        XCTAssertTrue(menuItem.waitForExistence(timeout: wait), "The + menu has no \(item)", file: file, line: line)
        menuItem.tap()
    }

    /// Saves the disc through the scanner with its default formats and clears the banner.
    private func save(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        openAddMenuItem("Scan a Shelf", file: file, line: line)
        let field = app.textFields["page.scanning.manualEntry.field"]
        XCTAssertTrue(field.waitForExistence(timeout: wait), "Manual entry field didn't appear", file: file, line: line)
        field.tapAndType(barcode, file: file, line: line)
        app.buttons["page.scanning.manualEntry.search"].tap()
        XCTAssertTrue(app.staticTexts["page.confirm.title"].waitForExistence(timeout: wait), "Confirm sheet didn't appear", file: file, line: line)
        app.buttons["page.confirm.add"].tap()
        dismissBanner(file: file, line: line)
    }

    /// Adds Hoppers by title search with Blu-ray, as TitleSearchAddUITests does.
    private func addHoppersByTitleSearch(file: StaticString = #filePath, line: UInt = #line) {
        openAddMenuItem("Search by Title", file: file, line: line)
        let searchField = app.textFields["page.titleSearch.field"]
        XCTAssertTrue(searchField.waitForExistence(timeout: wait), "Search by Title didn't open the search", file: file, line: line)
        searchField.tapAndType("hoppers", file: file, line: line)

        let result = app.buttons.matching(identifier: "page.titleSearch.result")
            .matching(NSPredicate(format: "label == %@", "Hoppers, Movie · 2026")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: wait), "No Hoppers result", file: file, line: line)
        result.tap()

        let add = app.buttons["page.confirmTitle.add"]
        XCTAssertTrue(add.waitForExistence(timeout: wait), "Picking Hoppers didn't open Your Copy", file: file, line: line)
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ OR (elementType == %d AND label == %@)",
                                  "page.confirmTitle.format.bluray", XCUIElement.ElementType.button.rawValue, "Blu-ray"))
            .firstMatch.tap()
        add.tap()
        dismissBanner(file: file, line: line)
    }
}
