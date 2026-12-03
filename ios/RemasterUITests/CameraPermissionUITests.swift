//
//  CameraPermissionUITests.swift
//  RemasterUITests
//
//  The scanner sheet when the camera can't be used (RMSTR-12 AC 1 and 2).
//
//  The Simulator has no camera scanner, so these launch with SIMULATED_SERVICES
//  plus SIMULATED_CAMERA in the launch environment. SimulatedPermissionService
//  then reports scanning as supported, with the given camera permission:
//  - notDetermined: the "prompt" stays up for 3 s, then the answer is denied
//  - denied
//  - restricted
//  It never reports authorized, because that would create a real camera scanner
//  in the Simulator. Without SIMULATED_CAMERA, scanning is unsupported and the
//  sheet shows the manual entry form, as every other UI test expects.
//
//  Not covered here: camera unavailable (Try Again). That comes from the scanner
//  failing to start, which can only happen on a device.
//

import XCTest

@MainActor
final class CameraPermissionUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["SIMULATED_SERVICES"]
    }

    // MARK: Without SIMULATED_CAMERA, the Simulator behaves as before

    func testWithoutASimulatedCameraTheSheetShowsManualEntry() {
        launchAndOpenScanner(camera: nil)

        XCTAssertTrue(manualEntryField.waitForExistence(timeout: 5), "The scanner should fall back to the manual entry form")
        XCTAssertFalse(fallbackTitle.exists, "A device that can't scan shouldn't show the camera fallback")
        XCTAssertFalse(searchByTitle.exists, "A device that can't scan shouldn't offer Search by Title in the scanner")
    }

    // MARK: AC 1: while the permission prompt is up

    func testWhileThePromptIsUpTheCameraAreaIsBlank() {
        launchAndOpenScanner(camera: "notDetermined")

        XCTAssertTrue(enterManually.waitForExistence(timeout: 5), "The scanner's panel is missing")
        XCTAssertFalse(fallbackTitle.exists, "The camera area should be blank while the prompt is up")
        XCTAssertFalse(searchByTitle.exists, "Search by Title shouldn't appear before the prompt is answered")
        XCTAssertFalse(manualEntryField.exists, "The sheet shouldn't fall back to manual entry while asking")

        // The simulated prompt is answered "Don't Allow" after 3 s.
        XCTAssertTrue(fallbackTitle.waitForExistence(timeout: 10), "Answering the prompt should show the camera fallback")
        XCTAssertEqual(fallbackTitle.label, "Camera access is off")
        XCTAssertTrue(searchByTitle.waitForExistence(timeout: 5), "Search by Title should appear once access is denied")
    }

    // MARK: AC 2: camera access denied

    func testDeniedExplainsAndOffersSettingsTypingAndSearch() {
        launchAndOpenScanner(camera: "denied")

        XCTAssertTrue(fallbackTitle.waitForExistence(timeout: 5), "Denied access should show the camera fallback")
        XCTAssertEqual(fallbackTitle.label, "Camera access is off")
        XCTAssertTrue(openSettings.exists, "Denied access should offer Open Settings")
        XCTAssertTrue(enterManually.exists, "Denied access should still offer Enter Barcode Manually")
        XCTAssertTrue(searchByTitle.exists, "Denied access should offer Search by Title")
        XCTAssertFalse(tryAgain.exists, "Try Again is only for a camera that couldn't start")
        // Open Settings isn't tapped: it would leave the app.
    }

    func testDeniedSearchByTitleOpensTitleSearchInTheSheet() {
        launchAndOpenScanner(camera: "denied")
        XCTAssertTrue(searchByTitle.waitForExistence(timeout: 5), "Search by Title is missing")

        searchByTitle.tap()

        XCTAssertTrue(titleSearchField.waitForExistence(timeout: 5), "Search by Title should open the title search")
        XCTAssertTrue(backButton.waitForExistence(timeout: 5), "The title search should be pushed, with Back")

        backButton.tap()
        XCTAssertTrue(fallbackTitle.waitForExistence(timeout: 5), "Back should return to the scanner")
    }

    func testDeniedEnterBarcodeManuallyOpensTheForm() {
        launchAndOpenScanner(camera: "denied")
        XCTAssertTrue(enterManually.waitForExistence(timeout: 5), "Enter Barcode Manually is missing")

        enterManually.tap()

        XCTAssertTrue(manualEntryField.waitForExistence(timeout: 5), "Enter Barcode Manually should open the form")
    }

    // MARK: AC 2: camera restricted (Screen Time or a device profile)

    func testRestrictedExplainsWithoutSettings() {
        launchAndOpenScanner(camera: "restricted")

        XCTAssertTrue(fallbackTitle.waitForExistence(timeout: 5), "Restricted access should show the camera fallback")
        XCTAssertEqual(fallbackTitle.label, "Camera restricted on this device")
        XCTAssertFalse(openSettings.exists, "Settings can't lift a restriction, so there should be no Open Settings")
        XCTAssertTrue(enterManually.exists, "Restricted access should still offer Enter Barcode Manually")
        XCTAssertTrue(searchByTitle.exists, "Restricted access should offer Search by Title")
    }

    // MARK: Helpers

    private func launchAndOpenScanner(camera: String?, file: StaticString = #filePath, line: UInt = #line) {
        if let camera {
            app.launchEnvironment["SIMULATED_CAMERA"] = camera
        }
        app.launch()

        XCTAssertTrue(addNew.waitForExistence(timeout: 10), "Library's + button is missing", file: file, line: line)
        addNew.tap()
        let scan = app.collectionViews.buttons["Scan a Shelf"].firstMatch
        XCTAssertTrue(scan.waitForExistence(timeout: 5), "The + menu has no Scan a Shelf", file: file, line: line)
        scan.tap()
    }

    private var addNew: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label IN {'Add new', 'Add'}")).firstMatch
    }

    private var fallbackTitle: XCUIElement {
        app.staticTexts["page.scanning.cameraFallback.title"]
    }

    private var openSettings: XCUIElement {
        app.buttons["page.scanning.openSettings"].firstMatch
    }

    private var tryAgain: XCUIElement {
        app.buttons["page.scanning.tryAgain"].firstMatch
    }

    private var enterManually: XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'page.scanning.enterManually' OR label == 'Enter Barcode Manually'")).firstMatch
    }

    /// Matched by identifier only: the empty library behind the sheet has its own
    /// Search by Title button with the same label.
    private var searchByTitle: XCUIElement {
        app.buttons["page.scanning.searchByTitle"].firstMatch
    }

    private var manualEntryField: XCUIElement {
        app.textFields["page.scanning.manualEntry.field"]
    }

    private var titleSearchField: XCUIElement {
        app.textFields["page.titleSearch.field"]
    }

    /// Back is in a vertical rail outside any navigation bar on iPhone Duo, so
    /// match it by identifier or label anywhere.
    private var backButton: XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == 'BackButton' OR label == 'Back'")).firstMatch
    }
}
