//
//  LibraryUITests.swift
//  RemasterUITests
//
//  The Library tab (RMSTR-18): a card for each saved title (AC 1), the title
//  page a card opens (AC 5), and deleting from the title page or the card's
//  context menu (AC 6). RMSTR-75: the grid lists titles, one card however many
//  copies are owned; the title page has a section per copy, with an Edit button
//  that opens the copy's Edit Copy sheet, where the copy can be deleted.
//
//  The app launches with SIMULATED_SERVICES, so the library starts empty in an
//  in-memory store and lookups come from ios/Mocks/Editions.bundle. Discs are
//  saved through the scanner (Library's + menu), as AddToLibraryUITests
//  does:
//  - WandaVision (786936900378): matched, 4K UHD, steelbook + collector's.
//  - Hoppers (043396648654): matched, 4K UHD + Blu-ray, steelbook.
//  - The Grinch (0191329282809): unmatched (no TMDB title or kind), anniversary.
//
//  On the title page each LabeledContent row is one accessibility element
//  whose label reads "<row>, <value>" (what VoiceOver says), so rows are found
//  by their identifier and checked against that whole label. Formats, HDR and
//  Packaging are the exception (RMSTR-63): their label can carry an "Entered by
//  you" caption, so the identifier sits on the value text alone and those rows
//  are checked against the value. The page's subtitle (the distributor for one
//  copy, "N copies" for several) has no identifier, so it's found by its text.
//
//  The Edit Copy sheet is a Form, which only creates the rows on screen, and
//  Delete This Copy sits below the fold under the field sections (RMSTR-63).
//  The sheet is found by its Close, and the form is scrolled to Delete before
//  it's used.
//
//  Whether a deleted copy stays deleted after relaunch can't be checked here
//  (the simulated store is in memory); LibraryServiceTests covers the save.
//
//  Every wait uses `wait` (15 s). These tests chain a scan, a save, the grid
//  and the detail screen, and on CI they run on parallel simulator clones at
//  low priority, where a step can take several seconds; 5 s waits failed one
//  test per CI run, a different one each time. A wait ends as soon as its
//  element appears, so passing runs aren't slower.
//

import XCTest

@MainActor
final class LibraryUITests: XCTestCase {
    private var app: XCUIApplication!

    /// How long any step may take. See the header for why it's generous.
    private let wait: TimeInterval = 15

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // Show every card: the Library filter (RMSTR-19) is kept in UserDefaults across launches.
        app.launchArguments = ["SIMULATED_SERVICES", "-formatFilter", "All"]
        app.launch()
    }

    // MARK: AC 1: a card with the title and a format badge

    func testSavedDiscShowsAsACardWithTitleAndFormat() {
        save("786936900378")

        openLibrary()

        let card = card(titled: "WandaVision")
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for the saved disc. Cards: \(cardLabels)")
        XCTAssertTrue(card.label.contains("4K"), "The card doesn't show the 4K format badge: \(card.label)")
    }

    func testAComboPackCardShowsBothFormats() {
        save("043396648654")

        openLibrary()

        let card = card(titled: "Hoppers")
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for Hoppers. Cards: \(cardLabels)")
        XCTAssertTrue(card.label.contains("4K"), "Card label: \(card.label)")
        XCTAssertTrue(card.label.contains("BD"), "The card doesn't show the Blu-ray badge: \(card.label)")
    }

    // MARK: AC 5: tapping a card shows the entry's details

    func testTappingACardOpensItsDetails() {
        save("786936900378")
        openLibrary()

        openDetail(titled: "WandaVision")

        XCTAssertEqual(detailTitle.label, "WandaVision")
        XCTAssertEqual(detailRow("formats").label, "4K UHD")
        XCTAssertEqual(detailRow("hdrFormats").label, "HDR10")
        XCTAssertEqual(detailRow("edition").label, "Edition, Collector's")
        XCTAssertEqual(detailRow("packaging").label, "Steelbook, Memorabilia")
        for row in ["formats", "hdrFormats", "packaging"] {
            XCTAssertFalse(detailRow("\(row).enteredByYou").exists, "\(row) is marked Entered by you on a copy nobody edited")
        }
        // On iPhone Duo's outer screen the UPC row starts below the fold.
        scrollToDetailDelete()
        XCTAssertEqual(detailRow("upc").label, "UPC, 786936900378")
    }

    // MARK: RMSTR-75: one card per title, a section per copy

    func testOneCopyReadsAsYourCopyWithItsDistributor() {
        save("786936900378")
        openLibrary()

        openDetail(titled: "WandaVision")

        XCTAssertTrue(yourCopyHeader.exists, "A single copy's section isn't headed Your Copy")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "Disney / Buena Vista")).firstMatch.exists, "The subtitle doesn't show the distributor")
        XCTAssertFalse(sortButton.exists, "The sort menu shows with only one copy")
    }

    func testTwoCopiesShareOneCardWithASectionEach() {
        save("786936900378")
        saveAnotherCopy("786936900378")
        openLibrary()

        XCTAssertTrue(card(titled: "WandaVision").waitForExistence(timeout: wait), "No card for WandaVision. Cards: \(cardLabels)")
        XCTAssertEqual(cards.count, 1, "Two copies of one title made \(cards.count) cards: \(cardLabels)")

        openDetail(titled: "WandaVision")

        XCTAssertTrue(copiesSubtitle(2).waitForExistence(timeout: wait), "The subtitle doesn't count the copies")
        XCTAssertTrue(sortButton.exists, "No sort menu with two copies")

        scrollToBothCopies()
        XCTAssertEqual(editButtons.count, 2, "Expected an Edit button per copy")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "page.titleDetail.copySection.formats").count, 2,
                       "Expected a section per copy")

        scrollToPageEnd()
        XCTAssertFalse(detailDelete.exists, "Delete from Library shows with several copies; each copy is deleted from its own sheet")
    }

    // MARK: RMSTR-75 AC 11: Edit opens the copy's Edit Copy sheet

    func testEditOpensTheCopysSheetAndCloseDismissesIt() {
        save("786936900378")
        openLibrary()
        openDetail(titled: "WandaVision")

        openEditSheet()
        XCTAssertTrue(app.staticTexts["WandaVision: The Complete Series"].exists, "The sheet doesn't name the copy")

        editSheetClose.tap()

        XCTAssertTrue(editSheetClose.waitForNonExistence(timeout: wait), "Close didn't dismiss the Edit Copy sheet")
        XCTAssertTrue(detailTitle.exists, "Closing the sheet left the title page")
    }

    // MARK: RMSTR-75 AC 12: deleting a copy

    func testDeletingOneOfTwoCopiesKeepsTheTitle() {
        save("786936900378")
        saveAnotherCopy("786936900378")
        openLibrary()
        openDetail(titled: "WandaVision")
        XCTAssertTrue(copiesSubtitle(2).waitForExistence(timeout: wait), "The test needs two copies")

        openEditSheet()
        scrollToEditSheetDelete()
        editSheetDelete.tap()
        XCTAssertTrue(app.staticTexts["Delete this copy?"].waitForExistence(timeout: wait), "The dialog doesn't say only this copy goes")
        XCTAssertTrue(confirmCopyDelete.waitForExistence(timeout: wait), "No Delete Copy in the dialog")
        XCTAssertEqual(confirmCopyDelete.label, "Delete Copy")
        confirmCopyDelete.tap()

        XCTAssertTrue(editSheetClose.waitForNonExistence(timeout: wait), "The sheet stayed up after the delete")
        XCTAssertTrue(detailTitle.exists, "Deleting one of two copies left the title page")
        XCTAssertTrue(copiesSubtitle(2).waitForNonExistence(timeout: wait), "The page still counts two copies")
        XCTAssertTrue(yourCopyHeader.waitForExistence(timeout: wait), "The page didn't fall back to the single-copy layout")
        goBack()
        XCTAssertTrue(card(titled: "WandaVision").waitForExistence(timeout: wait), "The title's card went with one of its copies")
    }

    func testDeletingTheLastCopyFromItsSheetRemovesTheCard() {
        save("786936900378")
        openLibrary()
        openDetail(titled: "WandaVision")

        openEditSheet()
        scrollToEditSheetDelete()
        editSheetDelete.tap()
        XCTAssertTrue(app.staticTexts["Delete WandaVision?"].waitForExistence(timeout: wait), "The dialog doesn't say the title goes too")
        XCTAssertTrue(confirmCopyDelete.waitForExistence(timeout: wait), "No Delete in the dialog")
        XCTAssertEqual(confirmCopyDelete.label, "Delete")
        confirmCopyDelete.tap()

        XCTAssertTrue(editSheetClose.waitForNonExistence(timeout: wait), "The sheet stayed up after the delete")
        XCTAssertTrue(card(titled: "WandaVision").waitForNonExistence(timeout: wait), "The title's card is still in the grid")
        XCTAssertFalse(detailTitle.exists, "The deleted title's page is still showing")
    }

    // The Grinch has no TMDB match, so its copy has no kind: opening it used to
    // force-unwrap a nil kind and crash.
    func testAnUnmatchedDiscOpensItsDetails() {
        save("0191329282809")
        openLibrary()

        openDetail(titled: "Grinch")

        XCTAssertEqual(detailTitle.label, "Dr. Seuss' How the Grinch Stole Christmas")
        XCTAssertEqual(detailRow("edition").label, "Edition, Anniversary")
    }

    // MARK: AC 6: deleting removes the entry from the grid

    func testDeleteAsksFirst() {
        save("786936900378")
        openLibrary()
        openDetail(titled: "WandaVision")

        scrollToDetailDelete()
        detailDelete.tap()

        XCTAssertTrue(confirmDelete.waitForExistence(timeout: wait), "Delete didn't ask for confirmation")
    }

    func testCancellingDeleteKeepsTheCopy() {
        save("786936900378")
        openLibrary()
        openDetail(titled: "WandaVision")
        scrollToDetailDelete()
        detailDelete.tap()
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: wait), "Delete didn't ask for confirmation")

        cancelDelete()

        XCTAssertTrue(confirmDelete.waitForNonExistence(timeout: wait), "The confirmation stayed up after Cancel")
        // The page is scrolled to Delete, so the title may be off screen.
        XCTAssertTrue(detailDelete.exists, "Cancelling left the detail screen")
        goBack()
        XCTAssertTrue(card(titled: "WandaVision").waitForExistence(timeout: wait), "The card went away after cancelling Delete")
    }

    func testDeletingFromTheDetailScreenRemovesTheCard() {
        save("786936900378")
        openLibrary()
        openDetail(titled: "WandaVision")

        scrollToDetailDelete()
        detailDelete.tap()
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: wait), "Delete didn't ask for confirmation")
        confirmDelete.tap()

        XCTAssertTrue(detailDelete.waitForNonExistence(timeout: wait), "The detail screen stayed up after Delete")
        XCTAssertTrue(card(titled: "WandaVision").waitForNonExistence(timeout: wait), "The deleted title's card is still in the grid")
    }

    func testDeletingOneTitleLeavesTheOthers() {
        save("786936900378")
        save("043396648654")
        openLibrary()
        openDetail(titled: "Hoppers")

        scrollToDetailDelete()
        detailDelete.tap()
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: wait), "Delete didn't ask for confirmation")
        confirmDelete.tap()

        XCTAssertTrue(card(titled: "Hoppers").waitForNonExistence(timeout: wait), "Hoppers is still in the grid")
        XCTAssertTrue(card(titled: "WandaVision").exists, "Deleting Hoppers also removed WandaVision")
    }

    func testDeletingFromTheCardMenuRemovesTheCard() {
        save("786936900378")
        openLibrary()
        let card = card(titled: "WandaVision")
        XCTAssertTrue(card.waitForExistence(timeout: wait), "No card for the saved disc. Cards: \(cardLabels)")

        let menuDelete = openContextMenuDelete(on: card)
        menuDelete.tap()
        confirmGridDelete()

        XCTAssertTrue(card.waitForNonExistence(timeout: wait), "The card is still in the grid after deleting from its menu")
    }

    // MARK: Helpers

    /// Long-presses the card and returns its context menu's Delete. On a busy
    /// runner a press can end before it's recognised as a long press, so if no
    /// menu opens, it presses once more before failing.
    private func openContextMenuDelete(on card: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let menuDelete = app.buttons["Delete"].firstMatch

        card.press(forDuration: 1.2)
        if !menuDelete.waitForExistence(timeout: wait) {
            card.press(forDuration: 2)
            XCTAssertTrue(menuDelete.waitForExistence(timeout: wait), "The card's context menu has no Delete, after two long presses", file: file, line: line)
        }

        return menuDelete
    }

    /// The grid's "Delete title?" confirmation (RMSTR-75: the card menu deletes
    /// the whole title, so it asks first). The dialog shows as a popover, so its
    /// Delete is found by identifier through `firstMatch`.
    private func confirmGridDelete(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["Delete title?"].waitForExistence(timeout: wait), "Deleting from the card menu didn't ask first", file: file, line: line)
        app.buttons["page.library.delete.confirm"].firstMatch.tap()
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

    private var detailTitle: XCUIElement {
        app.staticTexts["page.titleDetail.title"]
    }

    private func detailRow(_ name: String) -> XCUIElement {
        app.descendants(matching: .any)["page.titleDetail.copySection.\(name)"].firstMatch
    }

    private var detailDelete: XCUIElement {
        app.buttons["page.titleDetail.delete"]
    }

    /// Scrolls the title page until Delete from Library is on screen. A show's
    /// "Seasons you own" section (RMSTR-79) pushes it below the fold, and the
    /// form doesn't create it until then.
    private func scrollToDetailDelete(file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<8 where !(detailDelete.exists && detailDelete.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(detailDelete.waitForExistence(timeout: wait), "No Delete from Library on a single copy's page", file: file, line: line)
    }

    /// Scrolls in short drags until both copies' headers and Formats rows exist
    /// at once. A full swipe could carry the first copy off screen.
    private func scrollToBothCopies() {
        let formats = app.descendants(matching: .any).matching(identifier: "page.titleDetail.copySection.formats")
        for _ in 0..<8 where editButtons.count < 2 || formats.count < 2 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
    }

    /// Scrolls the title page to its closing footer, the last thing on it.
    private func scrollToPageEnd(file: StaticString = #filePath, line: UInt = #line) {
        let footer = app.staticTexts["Your library is stored only on this iPhone"]
        for _ in 0..<8 where !(footer.exists && footer.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(footer.waitForExistence(timeout: wait), "Didn't reach the end of the title page", file: file, line: line)
    }

    /// The single copy's section header. It's drawn uppercased, so it's matched
    /// without regard to case.
    private var yourCopyHeader: XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Your Copy")).firstMatch
    }

    /// The page's subtitle ("TV · 2021 · 2 copies"), when it counts copies.
    private func copiesSubtitle(_ count: Int) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "\(count) copies")).firstMatch
    }

    private var sortButton: XCUIElement {
        app.buttons["page.titleDetail.sort"].firstMatch
    }

    private var editButtons: XCUIElementQuery {
        app.buttons.matching(identifier: "page.titleDetail.copySection.edit")
    }

    private var editSheetDelete: XCUIElement {
        app.buttons["page.editCopy.delete"]
    }

    private var editSheetClose: XCUIElement {
        app.buttons["page.editCopy.dismiss"].firstMatch
    }

    /// The Edit Copy dialog's Delete or Delete Copy. A dialog button with an
    /// identifier shows up twice in the accessibility tree, hence firstMatch.
    private var confirmCopyDelete: XCUIElement {
        app.buttons["page.editCopy.delete.confirm"].firstMatch
    }

    /// Opens the first copy's Edit Copy sheet.
    private func openEditSheet(file: StaticString = #filePath, line: UInt = #line) {
        let edit = editButtons.firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: wait), "No Edit button on the title page", file: file, line: line)
        edit.tap()
        XCTAssertTrue(editSheetClose.waitForExistence(timeout: wait), "Edit didn't open the Edit Copy sheet", file: file, line: line)
    }

    /// Scrolls the Edit Copy form until Delete This Copy is on screen. The form
    /// doesn't create it until then, so XCUITest can't scroll to it by itself.
    private func scrollToEditSheetDelete(file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<8 where !(editSheetDelete.exists && editSheetDelete.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(editSheetDelete.waitForExistence(timeout: wait), "No Delete This Copy in the Edit Copy sheet", file: file, line: line)
    }

    /// The confirmation dialog's Delete. A dialog button with an identifier
    /// shows up twice in the accessibility tree, hence firstMatch.
    private var confirmDelete: XCUIElement {
        app.buttons["page.titleDetail.delete.confirm"].firstMatch
    }

    /// On iPhone the confirmation is an action sheet with a Cancel button; as a
    /// popover (wider layouts) tapping outside it is the cancel.
    private func cancelDelete() {
        let cancel = app.buttons["Cancel"].firstMatch
        if cancel.exists && cancel.isHittable {
            cancel.tap()
        } else {
            app.otherElements["PopoverDismissRegion"].firstMatch.tap()
        }
    }

    /// By the back button's identifier: on iPhone Duo the toolbar is a vertical
    /// rail outside the NavigationBar element, so there's no bar to look in.
    private func goBack() {
        let back = app.buttons["BackButton"].firstMatch
        if back.exists {
            back.tap()
        } else {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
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
        XCTAssertTrue(detailTitle.waitForExistence(timeout: wait), "Tapping the \(title) card didn't open its details", file: file, line: line)
    }

    private var banner: XCUIElement {
        app.descendants(matching: .any)["banner.added"].firstMatch
    }

    private var manualEntryField: XCUIElement {
        app.textFields["page.scanning.manualEntry.field"]
    }

    /// Opens the scanner from Library's + menu, looks up the barcode and waits for the confirm sheet.
    private func openConfirm(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        // Library's + is a menu: Scan a Shelf or Search by Title. Matched by label,
        // "Add new" or the plain + image's "Add".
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
    }

    private func dismissBanner(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(banner.waitForExistence(timeout: wait), "The disc wasn't saved", file: file, line: line)
        banner.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: wait), "Banner didn't dismiss", file: file, line: line)
    }

    /// Saves the disc through the scanner with its default formats and clears the banner.
    private func save(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        openConfirm(barcode, file: file, line: line)
        app.buttons["page.confirm.add"].tap()
        dismissBanner(file: file, line: line)
    }

    /// Saves a second copy of a disc that's already in the library.
    private func saveAnotherCopy(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        openConfirm(barcode, file: file, line: line)
        app.buttons["page.confirm.add"].tap()
        let addAnotherCopy = app.buttons["Add Another Copy"].firstMatch
        XCTAssertTrue(addAnotherCopy.waitForExistence(timeout: wait), "No duplicate warning for the second copy", file: file, line: line)
        addAnotherCopy.tap()
        dismissBanner(file: file, line: line)
    }
}
