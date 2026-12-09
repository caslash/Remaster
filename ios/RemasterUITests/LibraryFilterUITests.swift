//
//  LibraryFilterUITests.swift
//  RemasterUITests
//
//  Filtering the Library by format (RMSTR-19): the All / DVD / Blu-ray /
//  4K UHD control and the "N titles" count (AC 1), a combo pack under each of
//  its formats (AC 2), the empty state with Clear Filter (AC 3), and the
//  filter being remembered across tabs and relaunches (AC 4).
//
//  The app launches with SIMULATED_SERVICES, so the library starts empty in an
//  in-memory store. Discs are saved through the scanner, as LibraryUITests
//  does:
//  - WandaVision (786936900378): 4K UHD only.
//  - Hoppers (043396648654): 4K UHD + Blu-ray, a combo pack.
//  No sample edition is a DVD, so the DVD filter always matches nothing.
//
//  The filter is kept in UserDefaults ("formatFilter"), which outlives a
//  launch on the simulator. These tests can't pin it with a "-formatFilter All"
//  launch argument (the argument would win over every value the app writes, so
//  the filter could never change), so each test that saves a disc taps All
//  first. The other suites that look at cards do pass that argument, so a
//  filter left over from here can't hide their cards.
//
//  The count is the navigation subtitle, which can't carry an identifier; it's
//  found by its text ("2 titles").
//

import XCTest

@MainActor
final class LibraryFilterUITests: XCTestCase {
    private var app: XCUIApplication!

    /// How long any step may take. Generous for slow CI runners; see LibraryUITests.
    private let wait: TimeInterval = 15

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["SIMULATED_SERVICES"]
        app.launch()
    }

    // MARK: AC 1: pick a format, see only matching entries, the count updates

    func testTheFilterIsHiddenWhileTheLibraryIsEmpty() {
        openLibrary()

        XCTAssertTrue(app.staticTexts["Start your library"].waitForExistence(timeout: wait), "The empty library screen didn't show")
        XCTAssertFalse(filter.exists, "The format filter shows over an empty library")
    }

    func testTheFilterOffersAllAndEachFormat() {
        save("786936900378")
        openLibrary()
        showAll()

        for format in ["All", "DVD", "Blu-ray", "4K UHD"] {
            XCTAssertTrue(segment(format).exists, "The filter has no \(format) segment")
        }
    }

    func testTheCountShowsEveryTitleUnderAll() {
        save("786936900378")
        save("043396648654")
        openLibrary()
        showAll()

        XCTAssertTrue(count(2).waitForExistence(timeout: wait), "The count doesn't read 2 titles")
        XCTAssertTrue(card(titled: "WandaVision").exists, "WandaVision is missing under All. Cards: \(cardLabels)")
        XCTAssertTrue(card(titled: "Hoppers").exists, "Hoppers is missing under All. Cards: \(cardLabels)")
    }

    func testPickingAFormatShowsOnlyCopiesInThatFormat() {
        save("786936900378")
        save("043396648654")
        openLibrary()
        showAll()

        pick("Blu-ray")

        XCTAssertTrue(card(titled: "WandaVision").waitForNonExistence(timeout: wait), "WandaVision (4K only) still shows under Blu-ray. Cards: \(cardLabels)")
        XCTAssertTrue(card(titled: "Hoppers").exists, "Hoppers is missing under Blu-ray. Cards: \(cardLabels)")
        XCTAssertTrue(count(1).waitForExistence(timeout: wait), "The count doesn't read 1 title under Blu-ray")
    }

    // MARK: AC 2: a combo pack appears under each of its formats

    func testAComboPackShowsUnderBoth4KAndBluRay() {
        save("043396648654")
        openLibrary()
        showAll()

        pick("4K UHD")
        XCTAssertTrue(card(titled: "Hoppers").waitForExistence(timeout: wait), "Hoppers is missing under 4K UHD. Cards: \(cardLabels)")

        pick("Blu-ray")
        XCTAssertTrue(card(titled: "Hoppers").waitForExistence(timeout: wait), "Hoppers is missing under Blu-ray. Cards: \(cardLabels)")
    }

    // MARK: AC 3: a filter that matches nothing shows an empty state with Clear Filter

    func testAFilterWithNoMatchesShowsAnEmptyState() {
        save("786936900378")
        openLibrary()
        showAll()

        pick("DVD")

        XCTAssertTrue(app.staticTexts["No DVDs"].waitForExistence(timeout: wait), "No \"No DVDs\" empty state")
        XCTAssertTrue(app.staticTexts["Nothing in your library is on DVD."].exists, "The empty state has no description")
        XCTAssertTrue(clearFilter.exists, "The empty state has no Clear Filter")
        XCTAssertTrue(count(0).exists, "The count doesn't read 0 titles")
        XCTAssertTrue(filter.exists, "The filter went away with the empty state")
        XCTAssertEqual(cards.count, 0, "Cards still show under DVD: \(cardLabels)")
    }

    func testClearFilterShowsEveryTitleAgain() {
        save("786936900378")
        openLibrary()
        showAll()
        pick("DVD")
        XCTAssertTrue(clearFilter.waitForExistence(timeout: wait), "No Clear Filter under DVD")

        clearFilter.tap()

        XCTAssertTrue(card(titled: "WandaVision").waitForExistence(timeout: wait), "Clear Filter didn't bring WandaVision back. Cards: \(cardLabels)")
        XCTAssertTrue(segment("All").isSelected, "Clear Filter didn't select All")
        XCTAssertFalse(clearFilter.exists, "The empty state stayed up after Clear Filter")
    }

    func testDeletingTheLastMatchShowsTheEmptyStateNotTheEmptyLibrary() {
        save("786936900378")
        save("043396648654")
        openLibrary()
        showAll()
        pick("Blu-ray")
        let hoppers = card(titled: "Hoppers")
        XCTAssertTrue(hoppers.waitForExistence(timeout: wait), "Hoppers is missing under Blu-ray. Cards: \(cardLabels)")

        deleteFromContextMenu(hoppers)

        XCTAssertTrue(app.staticTexts["No Blu-rays"].waitForExistence(timeout: wait), "Deleting the last Blu-ray didn't show the \"No Blu-rays\" empty state")
        XCTAssertFalse(app.staticTexts["Start your library"].exists, "The empty library screen showed while WandaVision is still saved")
    }

    // MARK: AC 4: the last filter is remembered

    func testTheFilterIsRememberedAfterSwitchingTabs() {
        save("786936900378")
        save("043396648654")
        openLibrary()
        showAll()
        pick("Blu-ray")

        openTab("Upgrades")
        openLibrary()

        XCTAssertTrue(segment("Blu-ray").waitForExistence(timeout: wait), "The filter is missing after coming back to Library")
        XCTAssertTrue(segment("Blu-ray").isSelected, "Blu-ray isn't selected after coming back to Library")
        XCTAssertFalse(card(titled: "WandaVision").exists, "WandaVision shows, so the Blu-ray filter wasn't kept. Cards: \(cardLabels)")
    }

    /// The library is in memory under SIMULATED_SERVICES, so it's empty again
    /// after the relaunch; saving a 4K-only disc then lands on "No Blu-rays"
    /// if, and only if, the Blu-ray filter was kept.
    func testTheFilterIsRememberedAfterRelaunching() {
        save("043396648654")
        openLibrary()
        showAll()
        pick("Blu-ray")

        app.terminate()
        app.launch()
        save("786936900378")
        openLibrary()

        XCTAssertTrue(segment("Blu-ray").waitForExistence(timeout: wait), "The filter is missing after relaunching")
        XCTAssertTrue(segment("Blu-ray").isSelected, "Blu-ray isn't selected after relaunching")
        XCTAssertTrue(app.staticTexts["No Blu-rays"].waitForExistence(timeout: wait), "WandaVision (4K only) shows, so the Blu-ray filter wasn't kept. Cards: \(cardLabels)")
    }

    // MARK: Helpers

    private var filter: XCUIElement {
        app.segmentedControls["page.library.filter"].firstMatch
    }

    private func segment(_ label: String) -> XCUIElement {
        filter.buttons[label].firstMatch
    }

    /// Picks a segment and waits for it to be selected.
    private func pick(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let segment = segment(label)
        XCTAssertTrue(segment.waitForExistence(timeout: wait), "The filter has no \(label) segment", file: file, line: line)
        segment.tap()
        let selected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: segment)
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: wait), .completed, "\(label) didn't become selected", file: file, line: line)
    }

    /// Resets a filter left over from an earlier test (it's kept in UserDefaults).
    private func showAll(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(filter.waitForExistence(timeout: wait), "The format filter didn't appear", file: file, line: line)
        pick("All", file: file, line: line)
    }

    private func count(_ n: Int) -> XCUIElement {
        app.staticTexts[n == 1 ? "1 title" : "\(n) titles"].firstMatch
    }

    private var clearFilter: XCUIElement {
        app.buttons["page.library.filterEmpty.clear"].firstMatch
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

    /// Tabs are matched by identifier or label: iOS 27.0 doesn't expose `tab.*`
    /// identifiers, and on iPhone Duo the tabs are a rail, not a TabBar.
    private func openTab(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let tab = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "tab.\(name.lowercased())", name)).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: wait), "\(name) tab is missing", file: file, line: line)
        tab.tap()
    }

    private func openLibrary(file: StaticString = #filePath, line: UInt = #line) {
        openTab("Library", file: file, line: line)
    }

    /// Deletes a card through its context menu, pressing twice if a busy
    /// runner ends the first press before it counts as a long press.
    private func deleteFromContextMenu(_ card: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let menuDelete = app.buttons["Delete"].firstMatch
        card.press(forDuration: 1.2)
        if !menuDelete.waitForExistence(timeout: wait) {
            card.press(forDuration: 2)
            XCTAssertTrue(menuDelete.waitForExistence(timeout: wait), "The card's context menu has no Delete, after two long presses", file: file, line: line)
        }
        menuDelete.tap()
        confirmGridDelete(file: file, line: line)
    }

    /// The grid's "Delete title?" confirmation (RMSTR-75: the card menu deletes
    /// the whole title, so it asks first). The dialog shows as a popover, so its
    /// Delete is found by identifier through `firstMatch`.
    private func confirmGridDelete(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["Delete title?"].waitForExistence(timeout: wait), "Deleting from the card menu didn't ask first", file: file, line: line)
        app.buttons["page.library.delete.confirm"].firstMatch.tap()
    }

    private var banner: XCUIElement {
        app.descendants(matching: .any)["banner.added"].firstMatch
    }

    private var manualEntryField: XCUIElement {
        app.textFields["page.scanning.manualEntry.field"]
    }

    /// Saves the disc through the scanner (Library's + menu, manual entry) with
    /// its default formats, and clears the banner.
    private func save(_ barcode: String, file: StaticString = #filePath, line: UInt = #line) {
        openLibrary(file: file, line: line)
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

        app.buttons["page.confirm.add"].tap()
        XCTAssertTrue(banner.waitForExistence(timeout: wait), "The disc wasn't saved", file: file, line: line)
        banner.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: wait), "Banner didn't dismiss", file: file, line: line)
    }
}
