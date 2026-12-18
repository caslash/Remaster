# AGENTS.md — Remaster

> Working name: TBD (candidates discussed: Double Dip, Remaster, Shelf Life, Next Pressing, Spine). The repo and Xcode project are named **Remaster**.
> Status: proof of concept, running on iPhone. A tab shell (Library, Upgrades, Watchlist, Settings) wraps the scan flow, which opens as a sheet from Library: barcode scan (asking for camera access when the sheet first opens) or manual UPC entry → Remaster backend `GET /upc/{code}` → UPCMDB lookup, normalized server-side → confirm and save to the on-device library. A title can also be searched by name (backend `GET /search` → TMDB), from Library's Add new (+) menu or from the confirm sheet's "Not this title?". Library lists the saved titles, one card each however many copies are owned, and a title's page shows each copy (RMSTR-75); a TV copy records the seasons it covers, and a show's card and page count the seasons owned (RMSTR-79); Upgrades, Watchlist and Settings are placeholders.

This file is the shared context for agents working in this repo: how to build and work in the code, and the product context for planning and building the app. Items in the product context are labelled **Decided** (the product owner has committed to them) or **Proposed** (suggested, not yet confirmed). Treat Proposed items as defaults that may change, and flag any story or change that depends on one.

---

## Ground rule: agents never write app code

The owner writes all of the app's code by hand. This rule overrides any other instruction, skill, or command. The one exception is tests and the files that support testing and profiling (see below).

- **Never write, generate, or edit app code.** This covers Swift, TypeScript, and any other source, project files (`project.pbxproj`, entitlements, Info.plist, `package.json`, `tsconfig.json`, `nest-cli.json`), and build settings. Don't run code generators either (`nest new`, `nest generate`, …). Don't use `Edit`/`Write` or the Xcode write tools (`XcodeWrite`, `XcodeUpdate`, `XcodeInsertFile`, `AddEntitlement`, `AddInfoPlist`, `RunCodeSnippet`, …) on code.
- **Never give code snippets,** including one-liners, pseudo-code that's really Swift, "here's roughly what it looks like" examples, and diffs.
- **When asked for help, point the way.** Explain the concept, name the relevant API, type, or modifier, link Apple's documentation, ask a guiding question, or describe the steps in prose. Name the file and line to look at instead of showing the change.
- **Reviews are welcome, but say what's wrong without writing the fix.** Reviewing code and PRs is in scope. Describe each problem (`file:line`, what's wrong, why, and which direction to fix it in) without writing the fixed code.
- **Everything around the code is in scope:** stories and acceptance criteria, Jira, designs and mockups, documentation (including this file), agent config, research, builds, and reading code and build logs to diagnose problems.

If a request would need app code written, say so and offer guidance instead.

### Exception: tests and test support

Agents may write and edit tests, and the files in each app that exist only to support testing, previews, simulation or profiling (mocks, simulated services, seeders, sample data). Decided 2026-12-08; this replaces the narrower sample-editions allowance of 2026-11-08 (RMSTR-69).

- **Tests:** on iOS, `ios/RemasterTests/` (Swift Testing: `import Testing`, `@Test`, `#expect`) and `ios/RemasterUITests/` (XCTest UI tests). On the backend, `*.spec.ts` files under `backend/src/` and e2e specs under `backend/test/` (Jest).
- **Test and profiling support, iOS:** files that are compiled out of release builds as a whole (wrapped in `#if DEBUG` or `#if DEBUG || PROFILING`) or excluded from device builds. Today that's:
  - `ios/Mocks/Editions.bundle` and `ios/Mocks/Titles.bundle` (sample data for the simulated services)
  - `ios/Remaster/Services/Simulation/` (`SimulatedBarcodeService`, `SimulatedTitleService`, `SimulatedPermissionService`)
  - `ios/Remaster/Models/Preview/` (`LibrarySeeder`, `ArtworkGenerator`, `PreviewCopies`)
  - the preview and mock data in `ios/Remaster/Models/Extensions/` (`Copy+Mocks`, `Title+Mocks`, `Editions+Mocks`)
  - `ios/RemasterTests/Fixtures/`
  
  A new file of the same kind is in scope when it lives alongside these and is compiled out of release builds as a whole.
- **Test and profiling support, backend:** the recorded responses in `backend/src/upc/mock/` and `backend/src/tmdb/mock/`, other fixtures and test helpers only tests use, and data seed scripts for local development or profiling if one is added (not TypeORM migrations, which are app code).
- **Keep support files honest.** Sample data follows the real contracts (`backend/docs/edition-schema.md`, `backend/docs/search-endpoint.md`) and the SwiftData models; a simulated service behaves like the real one it stands in for. When a change alters behaviour that tests or this file rely on (a barcode, a query, a fake error, a `SIMULATED_CAMERA` value, the seeded library's size), update those tests and the descriptions here (iOS build, iOS tests) in the same change. Keep `SimulatedPermissionService`'s limits (never reports authorized, never shows a system prompt).
- **Still off-limits:** the code under test and any code that ships in a release build; the wiring that chooses a simulated service or seeder (the registrations and launch-argument checks in `App+Injection.swift`, `RemasterApp.swift` and elsewhere); the `#if` conditions and compilation flags themselves (`PROFILING` and friends); schemes, project and build files (including test target settings in `project.pbxproj`, `package.json`, and Jest config); and TypeORM migrations. If a support file starts being used by release code, it stops being in scope. If a support change needs new wiring (e.g. a new launch argument or a new protocol method on the real service), describe what's needed and let the owner make that change.
- **When a test fails because of the app code,** report the failure and the likely cause (`file:line`, what's wrong, which direction to fix it in) instead of changing the app code. Don't weaken, skip, or delete a test to make it pass.
- **When the code is hard to test** (e.g. a hard-wired `URLSession` or a missing seam for injecting a dependency), explain what would make it testable and let the owner make that change.
- Run the tests after writing them and report the results faithfully.

## Explaining complex concepts

When a concept is complex (new frameworks or APIs, concurrency, Combine, the Observation framework, NestJS modules and dependency injection, App Attest, data modelling trade-offs, and so on), walk the owner through it step by step rather than giving a one-paragraph summary:

1. Start with what problem the concept solves and why it matters here, tied to this codebase where possible.
2. Break it into small, ordered steps, one idea per step, each building on the last.
3. Point to where each step shows up (or will show up) in the repo (`file:line`) and link the relevant documentation.
4. Check understanding along the way: pause at natural break points, ask a guiding question, or offer to go deeper before moving on.
5. Finish with a short recap of the steps.

This is still prose and pointers, not code. The no-snippets rule above applies to explanations too.

## Working in this repo

Monorepo with two projects:

- `ios/` — SwiftUI iOS app (iOS 27 deployment target, Swift 5 language mode)
- `backend/` — NestJS v12 API, hosted on Railway

Agent config (`AGENTS.md`, `CLAUDE.md`, `.claude/`, `.mcp.json`) and `.gitignore` live at the repo root.

### iOS layout

- `ios/Remaster.xcodeproj` — Xcode project; targets `Remaster` (app), `RemasterTests` (unit tests) and `RemasterUITests` (UI tests)
- `ios/Remaster/RemasterApp.swift` — app entry point
- `ios/Remaster/App+Injection.swift` — FactoryKit `Container` registrations (dependency injection), including the SwiftData `ModelContainer`, opened through `AppMigrationPlan` (on disk, or in memory under `SIMULATED_SERVICES`, `SEED_LIBRARY` and previews)
- `ios/Remaster/ContentView.swift` — app shell (RMSTR-58): a `TabView` with Library, Upgrades, Watchlist and Settings tabs. It owns the one scanner sheet (`ScanningView`) and hands its subviews the `openScanner` / `closeScanner` environment actions (`Models/Extensions/EnvironmentValues+Values.swift`), so every entry point (Scan a Shelf in Library's Add new (+) menu, the empty library's Scan a Shelf button) opens the same sheet. There's no Scan tab; it was dropped as redundant with Add new (RMSTR-16).
- `ios/Remaster/Pages/` — one view per screen: `LibraryView` and `UpgradesView` (each with its own `NavigationStack`; Upgrades carries the tab badge; Library's Add new (+) is a menu with Scan a Shelf and Search by Title, and Library presents the title search in its own sheet with a Close; RMSTR-19: once the library has something in it, an All / DVD / Blu-ray / 4K UHD segmented control (`page.library.filter`) sits under the title and an "N titles" count is its navigation subtitle, in both the compact stack and the regular-width sidebar; a format shows the titles with any copy whose `ownedFormats` include it, so a combo pack shows under each of its formats; since RMSTR-75 the grid lists titles, one card each with the highest format owned across its copies (`Components/LibraryCardView`; under the title a show reads "N seasons" or "Complete series", `page.library.card.seasons`, and anything else its year, `page.library.card.year`; RMSTR-79), sorted by `Title.updatedAt`, and the card's context menu deletes the title with all its copies, after a "Delete title?" confirmation (`page.library.delete.confirm`); a filter that matches nothing shows "No DVDs" (etc.) with Clear Filter (`page.library.filterEmpty.clear`); the filter is kept in `@AppStorage("formatFilter")`, so it survives tab switches and relaunches. The filter's All is `DiscFormat.all`, which `DiscFormat.allCases` leaves out so the format pickers don't offer it; the filter lists `allFilterCases`), `TitleDetailView` (a title's page, RMSTR-75: the poster with the highest format owned, the title, and a subtitle with the distributor for one copy or "N copies" for several (a show adds "N seasons" before it, RMSTR-79); one section per copy (`Components/CopySectionView`), headed "Your Copy" for a single copy or by the copy's retail title (a show's copy by its seasons, "Seasons 1-3", when they're set), each with an Edit button (`page.titleDetail.copySection.edit`) that opens `EditCopyView`; with several copies a Sort Copies menu (`page.titleDetail.sort`) switches between Best First (highest format, then best HDR, then newest) and Newest First, kept in UserDefaults under `titleDetailSortMode`; RMSTR-79: a show also has By Season (the complete series first, then by lowest season, copies with no seasons last, ties best first), its default, and keeps its own choice under `showTitleDetailSortMode` (a title of unknown kind sorts like a movie). A show with seasons known gets a "Seasons you own" section above the copies, with Seasons ("1-9 (9 seasons)" or "Complete series", `page.titleDetail.seasonsOwned`) and Copies (`page.titleDetail.copiesOwned`), and a footer that says the show counts as owned in full when any copy is the complete series (`page.titleDetail.seasonsOwned.complete`), or otherwise which seasons are on more than one copy and that each counts once (`page.titleDetail.seasonsOwned.footer`); a copy whose seasons are all on another copy says so in its own footer ("Season 3 is also in Seasons 1-3. It counts once.", `page.titleDetail.copySection.seasonOverlap`); a single copy also gets Delete from Library (`page.titleDetail.delete`), and an unmatched one a "Title not confirmed" card whose Find This Title (`page.titleDetail.findTitle`) opens the title search in its `titleNotConfirmed` mode and moves the copy to the picked title; the copy rows (`page.titleDetail.copySection.*`) are Seasons for a TV copy (its seasons, or an old free-text note, or "Unknown"), Formats, HDR (`hdrFormats`) only when the copy includes 4K UHD ("Unknown" when not known, "None (SDR)" when the disc has none), Edition (the edition flags that are true, "Standard" when all are false, otherwise "Unknown"), Packaging (Steelbook, Memorabilia, Slipcover, "Standard case" when all are false, otherwise "Unknown"), Added and UPC. RMSTR-63: Formats, HDR and Packaging show the copy's effective values (the user's edit where there is one, the source otherwise), and an edited row gets an "Entered by you" caption with a pencil under its name (`….enteredByYou`); a title-search copy's Formats are always marked, since the user picked them. On those three rows the identifier is on the value text alone, so a UI test reads the value, not "<row>, <value>". A copy with no edition gets a section footer saying the details were entered by the user, or that Edit can fill them in), `EditCopyView` (the Edit Copy sheet for one copy, RMSTR-75: the copy's retail title with how it was added ("Added by title search", "Title not confirmed", or the title name) and its UPC, EAN or "no barcode", and Delete This Copy (`page.editCopy.delete`), whose confirmation reads "Delete this copy?" with Delete Copy while the title has other copies, or "Delete <title>?" with Delete for its last copy (`page.editCopy.delete.confirm`); deleting the last copy also removes the title and leaves the title page; Close is `page.editCopy.dismiss`. RMSTR-63: the sheet fills in a copy's details, with a section each for Formats In The Case, HDR (only while 4K UHD is picked) and Packaging (MultiPicker, with Unknown and Standard case / None (SDR)), and Save (`page.editCopy.save`). A section whose draft differs from its source has a footer starting "✎ Entered by you." followed by "From the scan: <value>." (or, with no edition, a note that there's no scanned value) and a Clear My Edit row (`page.editCopy.<formats|hdrFormats|packaging>.clear`) that puts the draft back to the source; a title-search copy's formats are always marked and have no Clear row. Delete This Copy sits below the fold, so UI tests scroll to it), `ConfirmScanView` (the confirm sheet after a lookup; RMSTR-79: a TV disc has a Seasons row (`page.confirm.season.link`) that opens `ChooseSeasonsView`, pre-filled from the retail title, and Add stays disabled, with "Choose the seasons on this disc to add it." (`page.confirm.chooseSeasons`) above it, until seasons or Complete series are chosen; a disc of other seasons of a show already owned is another copy; "Not this title? Search instead" pushes the title search, and picking a result updates the edition's title and pops back; RMSTR-73: when a copy of the same TMDB title is owned on another barcode, or with none, a card says "You own <title> on another copy" with the formats it's owned on (`page.confirm.ownedOther.*`) and the main action reads "Add as Another Copy" and saves without asking, unless a copy with the scanned barcode is also owned; Add to Library on a barcode already in the library pushes `DuplicateView`, while a rescan that adds a format still asks in a dialog), `DuplicateView` ("Already in your library", RMSTR-73: pushed onto the confirm sheet with no Back; shows the newest copy with the scanned barcode, its poster from the device, "You own this edition" with the number of copies with that barcode, and its formats, HDR, edition and date added; Add Another Copy saves a second copy, and Cancel and Close dismiss the confirm sheet back to the scanner; identifiers `page.duplicate.*`), `TitleSearchView` (search by name, RMSTR-16; it adds no toolbar of its own, so whoever presents it adds Close when it's a sheet, and a push gets Back), `ConfirmTitleSearchView` ("Your Copy", pushed when a result is picked from Library's title search, RMSTR-17: every format in the case through MultiPicker (`toastersocks/MultiPicker`, Swift package), the seasons for a TV show through `ChooseSeasonsView` (`page.confirmTitle.season.link`; Add is disabled until they're chosen, RMSTR-79), and a save with no edition: no barcode, or, when reached from a lookup that came back not found, that barcode, stored as the EAN if it has 13 digits and as the UPC otherwise (RMSTR-48)), `ChooseSeasonsView` (the Seasons screen, pushed from either confirm sheet, RMSTR-79: Complete series or Specific seasons (`page.chooseSeasons.scope.complete` / `.specific`), and for specific seasons a `Components/SeasonSelector` grid sized from the show's TMDB season count; while the count loads it says so, and with no count it offers 1-12 with Show more (`selector.season.showMore`); picks above the count are dropped; it changes its bindings straight away and saves nothing itself), `WatchlistView` and `SettingsView` (placeholders), and `ScanningView` (the scan flow, in its own `NavigationStack` inside the scanner sheet: the camera with a panel below it, manual entry pushed onto the stack, alerts for failed camera scans, the confirm sheet, Close in the toolbar; a not-found lookup's alert, from the camera or manual entry, offers Search by Title as its default action, which pushes the title search in its "Barcode not found" mode and then "Your Copy", both carrying the failed barcode, with the camera paused while they're open (RMSTR-48); it asks for camera access when the sheet opens, on devices that can scan, and holds a camera scan's confirm sheet or alert back for a moment so the result flash in `ScanHighlight` shows first)
- `ios/Remaster/ViewModels/` — `@Observable` view models: `ScanningViewModel` (runs the barcode lookup through the injected `BarcodeServicing`, and passes on the camera permission status and request from the injected `PermissionServicing`), `ConfirmScanViewModel` (also finds the title's other copies when the sheet opens or the title changes: `titleDuplicates`, `titleDuplicateOwnedFormats`, `hasBarcodeMatch`; and, for a TV disc, the seasons: `seasonScope` pre-filled from the retail title, `numberOfSeasons` loaded through `TitleServicing.fetchTVDetails`, `isSeasonNotSelected`; RMSTR-79), `DuplicateViewModel` (the copies with a barcode, newest first, for `DuplicateView`), `ConfirmTitleSearchViewModel`, `LibraryViewModel` (deletes a whole title from the card's context menu), `TitleDetailViewModel` (a title's copies in the chosen order, the sort options for its kind, the seasons owned and the shared-season notes (`sharedSeasonsNote`, `getCopySeasonOverlapNote(_:)`), the single copy's details, Delete from Library, and re-matching an unmatched copy), `EditCopyViewModel` (the Edit Copy sheet's draft, seeded from the copy's effective values; `changedFormats` / `changedHDRFormats` / `changedPackaging` compare it with the source and drive both the footers and Save, which stores one edit per changed field in the copy's `editableFieldsData`, or nothing; the clear functions put a field back to its source; and deleting one copy), and `TitleSearchViewModel` (debounced title search through `TitleServicing`; its `TitleSearchType` is `addTitle(upc:)` for a search without a confirmed disc, or `titleNotConfirmed(upc:prefillQuery:)` from the confirm sheet, pre-filled with the detected title)
- `ios/Remaster/Components/` — reusable views: `BarcodeScanner` (camera barcode scanner, VisionKit `DataScannerViewController`, laid out as a sheet: camera on top, a panel with instructions, Enter Barcode Manually and the privacy note below; takes the manual entry content, pushed from that button and shown in place of the camera on devices without a camera scanner (`isSupported`). RMSTR-12: UPC-A/EAN-13 and UPC-E only; a torch button (`Models/Flashlight`); scanning stops while a lookup and its result are shown, and the same barcode isn't looked up again while it stays in frame. When the camera can't be used it works out a `CameraUnavailableReason` from the permission status and whether the scanner failed to start or stopped, shows `CameraFallbackView` in the camera's place, and adds Search by Title to the panel, which pushes the title search and "Your Copy" inside the scanner sheet), `CameraFallbackView` (the camera area when it can't be used: a blank placeholder while the permission prompt is up, Open Settings when access is denied, a message only when it's restricted, Try Again when the scanner couldn't start), `ScanHighlight` (outlines a detected barcode, shows the lookup's progress over it, then flashes green or red; with its `ScanFeedback` and `Quad` types), `ManualEntryView` (the "Enter Barcode" form: pushed from the scanner's "Enter Barcode Manually" button, which pauses the camera until you go back, and used as that fallback in the Simulator; it shows its lookup's progress on the Look Up button and a failure under the field, so the barcode can be corrected in place; not found also raises an alert offering Search by Title, while other failures stay inline with Look Up as the retry (RMSTR-48, amended 2026-12-04)), `BarcodeTextField` (its digits-only field), `AddedToLibraryView` (the "Added to Library" banner shown after a save), `ToolbarCloseButton` (the toolbar Close used by every sheet, vertical on iPhone Duo from iOS 27.1), `SeasonSelector` (the season grid, one toggle per season, `card.season.<n>`), `LibraryCardView` (a Library card), `TitleSearchField`, `TitleSearchCard` (one search result) and `UnmatchedDiscCard` (the scanned disc's barcode card above the search), and `Poster` / `PosterFallbackImage`
- `ios/Remaster/Models/` — the library's SwiftData `@Model`s, `Copy` (a saved disc: "I own this edition of this release"; RMSTR-81; named by its edition's retail title, `upcTitle`, so copies of one title can be told apart, or by the TMDB name for a title search add) and `Title` (RMSTR-75: one per kind + TMDB ID, or one per unmatched disc; the grid's card, with the TMDB name, year, the poster as `imageData` with its `posterUpdatedAt` marker, `updatedAt` for the grid's order, and its `copies`, which it deletes with it), `Schema/` (the versioned SwiftData schema: `RemasterSchemaV1` (1.0.0) holds copies only, each with its own poster; `RemasterSchemaV2` (2.0.0) adds `Title`; `RemasterSchemaV3` (RMSTR-63) adds `Copy.editableFieldsData`, the user's edits to a copy kept apart from its source (`editionData` and `ownedFormats`), so changing the source (a rescan that adds a format, a title match, a future refresh) never overwrites them; top-level `Copy` and `Title` aliases point at the latest version so call sites don't name it; `AppMigrationPlan` lists the versions and the stages between them: its V1 → V2 stage keeps each V1 poster aside, then `MigrateCopies` groups the copies into titles (named after the newest copy, with a poster from any copy that had one), V2 → V3 is lightweight, and V3 → V4 (RMSTR-79: `RemasterSchemaV4` adds `Copy.seasonScopeData`, the copy's seasons as JSON) turns a copy whose old free-text `seasonNote` is exactly "Complete Series" into a complete series copy and leaves any other note as it was, with its seasons unset; a model change adds a new schema version and a stage rather than editing an old one), `EditableCopyFields` (the edit blob: an optional wrapper per field (formats, HDR, packaging); no wrapper means not edited, a wrapper holding nil means edited to Unknown), `Extensions/Copy+GettersAndSetters` (`effectiveFormats` / `effectiveHDRFormats` / `effectivePackaging`, the edit where there is one and the source otherwise, which every screen, the Library filter, the sort, the banner and the duplicate checks read; `was…Edited`; and `getEditableFields()` / `setEditableFields(_:)`, the one place the edit blob is decoded and encoded, storing nil when there are no edits), `Edition` (the backend's normalized schema; `EditionFlags.getText()` and `Packaging.getText()` give the Edition and Packaging rows' text), `TMDBTitle` (the nested TMDB title), `SeasonScope` (RMSTR-79: the seasons a TV copy covers, `.complete` or `.specific(seasons: Set<Int>)`; reads them from a retail title ("Seasons 1-3", "The Fourth Season", "The Complete Series"), gives the text shown for them (`selectionText`), and says whether two copies overlap; `Extensions/Set+SeasonLabel` gives the "1-3, 5" runs), `TVDetails` (a show's TMDB season count), `Extensions/Title+GettersAndSetters` (`getSeasonScope()`: the seasons owned across a show's copies, each counted once, or Complete series if any copy is), `Copy.getSeasonScope()` / `setSeasonScope(_:)` (in `Copy+GettersAndSetters`, the one place a copy's seasons are decoded and encoded), `Extensions/` (also DEBUG preview data: `Copy+Mocks`, `Title+Mocks`, `Editions+Mocks`), `Preview/LibrarySeeder` (the `SEED_LIBRARY` stress library: 500 titles with one copy each, each with its own name and made-up TMDB ID, about 1 in 20 unmatched and 1 in 10 without a cover; it builds titles itself rather than through `MigrateCopies`), `Errors/NetworkError`, `Extensions/VNBarcodeSymbology+String` (maps Vision symbologies to the backend's `shape` values), `CameraUnavailableReason` (why the scanner shows its fallback: not determined, denied, restricted or unavailable), `Flashlight` (the back camera's torch)
- `ios/Remaster/Services/` — `BarcodeService` (calls the backend over `URLSession` async/await), `TitleService` (title search, and `fetchTVDetails`: a show's season count from `GET /titles/tv/{tmdbId}`, waiting out one 503 for its Retry-After, and nil on any failure so the Seasons screen falls back to 1-12; RMSTR-79), `LibraryService` (saves a copy under its existing title or a new one; a rescan of a barcode already owned adds the formats that copy doesn't show yet (compared with its effective formats) to its source formats and, when the user edited its formats, to that edit too (RMSTR-63, amended 2026-12-13); a different barcode of the same title is another copy (for a show, an owned copy only counts as the same title when it shares a season, so another season is simply another copy; a complete series, or an owned copy with no seasons set, shares every season; RMSTR-79); deletes a copy and its title with its last copy, deletes a title with its copies, and moves a re-matched copy to the picked title, dropping a title left empty), `PosterService` (downloads, stores and serves posters per title), `RemasterService`, `PermissionService` (camera authorization status, kept as observable state and updated after the prompt is answered, and whether the device can scan, `DataScannerViewController.isSupported`; views ask it through `ScanningViewModel`, not VisionKit), the DEBUG-only `Simulation/SimulatedBarcodeService`, `Simulation/SimulatedTitleService` and `Simulation/SimulatedPermissionService`, and protocols in `Interfaces/`
- `ios/Mocks/Editions.bundle` — sample edition JSON read by `SimulatedBarcodeService`; `ios/Mocks/Titles.bundle` — sample search results read by `SimulatedTitleService`. Both are excluded from device builds
- `ios/RemasterTests/` — Swift Testing unit tests; JSON fixtures in `Fixtures/`
- `ios/RemasterUITests/` — XCTest UI tests
- `ios/Config/` — xcconfig files and the partial Info.plist (see Secrets)

### iOS build

From the repo root:

```sh
xcodebuild -project ios/Remaster.xcodeproj -scheme Remaster -destination 'generic/platform=iOS Simulator' build
```

Two shared schemes:

- `Remaster` — talks to the real backend at `REMASTER_BACKEND_BASE_URL`.
- `Remaster_Sim` — launches with the `SIMULATED_SERVICES` argument, so `App+Injection.swift` swaps in `SimulatedBarcodeService`, which serves the sample editions from `ios/Mocks/Editions.bundle` and fakes errors for the barcodes `000`, `400`, `404` and `503` (and `001`, which answers not found after 3 s, so a UI test can check the screen while a lookup is still running), and `SimulatedTitleService`, which answers searches for "hoppers", "grinch" and "wandavision" from `ios/Mocks/Titles.bundle` (anything else has no matches), and season counts from `Titles.bundle/Details` (Rick and Morty, The Office and WandaVision; any other show has none, so the Seasons screen offers 1-12), and fakes errors for the queries `000` (offline), `503` (busy), `504` and `unexpected`, and `SimulatedPermissionService`, which reports scanning as unsupported (so the scanner sheet shows manual entry) unless `SIMULATED_CAMERA` is set in the launch environment to `notDetermined` (the "prompt" is answered denied after 3 s), `denied` or `restricted`; then it reports scanning as supported with that camera permission, so the camera fallback can be reached without a camera. It never reports authorized, which would create a `DataScannerViewController` where VisionKit doesn't support one, and never shows a system prompt; keep it that way. Use it to work on the UI without a running backend.

### iOS tests

Two test targets, both included in both schemes:

- `RemasterTests` — Swift Testing unit tests. Normalized-edition JSON fixtures live in `ios/RemasterTests/Fixtures/` and are copied into the test bundle; load them with `Fixtures.load(_:)`. Run them with the `Remaster` scheme: under `Remaster_Sim` the `SIMULATED_SERVICES` context registrations in `App+Injection.swift` take precedence over a test's `register`, so a suite that stubs `barcodeService` or `titleService` gets the simulated service instead (`ScanningViewModelTests` fails that way).
- `RemasterUITests` — XCTest UI tests (Swift Testing can't drive UI). They launch the app with `SIMULATED_SERVICES` themselves, so they need no backend. The tests open the scanner from Library's Add new (+) menu (the button is matched by label, "Add new" or "Add"; its items are found under `app.collectionViews.buttons`, so they aren't confused with the empty library's buttons of the same name) and type barcodes into the manual entry field, because the camera scanner isn't available in the Simulator (`DataScannerViewController.isSupported` is false there, so the live camera, `ScanHighlight` and the camera-unavailable Try Again state can't be reached and are checked on a device; `CameraPermissionUITests` reaches the permission states of `CameraFallbackView` through `SIMULATED_CAMERA`, and finds the scanner's Search by Title by identifier, since the empty library behind the sheet has a button with the same label); a lookup typed there reports its failure inline (`page.scanning.manualEntry.error`); only not found also raises an alert there (`page.scanning.manualEntry.alert.*`, with Search by Title and OK), while failed camera scans report every failure in an alert (`page.scanning.alert.*`); `AppShellUITests` covers the tab shell and the scanner sheet's entry points, `TitleSearchUITests` the title search from both entry points, `TitleSearchAddUITests` adding a title by search ("Your Copy"), `FailedScanSearchUITests` adding a disc whose barcode wasn't found by title search, keeping the barcode (RMSTR-48), `AlreadyOwnedUITests` scanning a disc already owned, on the same barcode or another (RMSTR-73), `TVSeasonsUITests` a show owned season by season, from the Rick and Morty Season 7 (883929815852) and Season 8 (883929838790) discs and WandaVision's complete series: two seasons as two copies under one card, the card's season count, the title page's Seasons you own section, By Season, and the shared-season and owned-in-full notes (RMSTR-79), `LibraryUITests` the grid, the title page with its copy sections, the Edit Copy sheet and deleting a copy or a title (RMSTR-18, RMSTR-75), `EditCopyUITests` filling in a copy's details: the "Entered by you" footers and captions and Clear My Edit (RMSTR-63), `LibraryFilterUITests` the Library's format filter, its count, empty state and remembered value (RMSTR-19), and `CameraPermissionUITests` the scanner sheet when camera access is undecided, denied or restricted. Run the suite on both iPhone 18 Pro and iPhone Duo; layouts differ enough to break taps. Things that bite:
  - The Library's format filter is kept in UserDefaults, which outlives a launch on the simulator while the simulated library doesn't. A suite that looks at cards but never touches the filter launches with `-formatFilter All` so a leftover filter can't hide them; a suite that changes the filter can't use that argument (it overrides every value the app writes), so `LibraryFilterUITests` taps All at the start of each test instead. The count is the navigation subtitle, which takes no identifier, so it's found by its text ("2 titles").
  - The title page's copy sort is also kept in UserDefaults (`titleDetailSortMode` for movies, `showTitleDetailSortMode` for shows). `TVSeasonsUITests` pins the show sort with `-showTitleDetailSortMode bySeason`. UI tests that care which copy is listed first should look copies up by their own rows, not by position; `TitleDetailViewModelTests` clears and restores the value around each test.
  - A confirmation dialog shows as a popover from iOS 26, so a `.cancel` button isn't drawn in it; cancel by tapping outside its frame (as for any popover), and find its destructive action by identifier through `firstMatch`.
  - Elements are found by `accessibilityIdentifier` (`tab.*`, `page.scanning.*`, `page.confirm.*`, `page.duplicate.*`, `page.titleSearch.*`, `page.confirmTitle.*`, `page.library.*`, `page.titleDetail.*`, `page.editCopy.*`). An identifier on a container view is applied to every element inside it and overwrites their own, so put identifiers on leaf elements only.
  - iOS 27.0 doesn't expose identifiers set on a `Tab`, and 27.1 does, so the shell tests match tabs by identifier or label.
  - On iPhone Duo, on both the outer and the inner screen, the tabs are a vertical rail that isn't a `TabBar` element; don't query through `app.tabBars`. This is intended.
  - On iPhone Duo (both screens) toolbar buttons also sit in a vertical rail (`axisBehavior(.verticalPreferred)`) outside any `NavigationBar` element, so find Close and Back by identifier or label (`BackButton`), not through `app.navigationBars`.
  - On iPhone Duo's outer screen, form rows near the end can start under a bottom bar (e.g. "Your Copy"'s Add to Library). XCUITest only scrolls elements that are off screen, so a tap lands on the bar; swipe the form until the row's frame is above the bar first.
  - Tap a `Toggle`'s inner switch (`switches.firstMatch` of the row), not a point along the row; and dismiss a popover by tapping outside its frame, not through `PopoverDismissRegion`, of which a sheet and a popover each add one.
  - The "Added to Library" popup catches taps a few points beyond the banner's edge, so it must sit clear of the controls next to it (the + button, the tab bar).
  - An alert button with an identifier appears twice in the accessibility tree; tap it through `firstMatch`.
  - A button with `.buttonStyle(.plain)` only takes taps where its label draws something, not in a `Spacer`; give the label a `contentShape` (on the label, not the button) so the whole row responds. XCUITest taps an element's centre, so it finds these gaps.
  - A button merges its label's texts into one VoiceOver label, so hide decorative parts (e.g. a fallback poster that draws the title) with `accessibilityHidden`; the title search tests check results read as "<name>, <Movie|TV> · <year>".

From the repo root, run all tests:

```sh
xcodebuild test -project ios/Remaster.xcodeproj -scheme Remaster -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

Add `-only-testing:RemasterTests` or `-only-testing:RemasterUITests` to run one target. Tests need a concrete simulator; list them with `xcrun simctl list devices available`. Inside Xcode, use the `mcp__xcode-tools__*` test tools instead.

### iOS conventions

- Use the Observation framework (`@Observable`, `@ObservationIgnored`) rather than `ObservableObject`.
- Default actor isolation is `MainActor` (`SWIFT_DEFAULT_ACTOR_ISOLATION`). Services that do network or file work are marked `nonisolated`.
- Use Swift concurrency (`async`/`await`, `Task`) for asynchronous work.
- Dependencies are injected with FactoryKit: register them on `Container` in `App+Injection.swift`, and in an `@Observable` type, inject them with `@ObservationIgnored @Injected(...)`. Put services behind a protocol in `Services/Interfaces/` so they can be swapped for simulated or test doubles.
- Transient banners (toasts) are shown with PopupView (`exyte/PopupView`, Swift package): attach `.popup(item:)` at the app shell in `ContentView.swift`, customized as a `.floater()` at the top in compact width (with vertical padding so it clears the toolbar's + button) and at the bottom in regular width (iPhone Duo's inner screen; both Duo screens show the tabs as a side rail), with the banner's own view in `Components/` (e.g. `AddedToLibraryView`). Its default display mode is `.window`, so a popup appears above sheets and full-screen covers; PopupView draws no background of its own, so the banner view supplies its own.
- iPhone Duo's inner screen is mostly held open in **landscape** (owner, 2026-12-05), so designs draw it at 951 × 669 and layouts on it should be judged in landscape first.
- Keep new source files in `ios/Remaster/`: screens in `Pages/`, reusable views in `Components/`, view models in `ViewModels/`. The project uses synchronized folders, so new files there are picked up automatically; no `project.pbxproj` edit needed. Don't put `Info.plist` or `.xcconfig` files in `ios/Remaster/` (they'd be copied into the bundle as resources).

### Backend

- NestJS v12 in `backend/`, managed with pnpm. Requires Node 24.9+ (`.nvmrc`). Setup and local HTTPS are in `backend/README.md`; architecture is in section 3.
- `src/main.ts` — bootstrap; serves HTTPS when `backend/secrets/` certs exist (gitignored), plain HTTP otherwise.
- `src/app.module.ts` — `ConfigModule` with zod validation of the env (`UPCMDB_LOOKUP_URL`, `UPCMDB_API_KEY`, `TMDB_BASE_URL`, `TMDB_READ_ACCESS_TOKEN`, `DATABASE_URL`), the TypeORM connection, the global `TimingInterceptor`, and the global `RetryAfterExceptionFilter` (registered with `APP_FILTER`).
- `src/cli.ts` — standalone entry point (no HTTP server) for `pnpm rebuild:editions`, which re-normalizes stored editions from their raw JSON (RMSTR-70).
- `src/common/app.interceptor.ts` — `TimingInterceptor`: logs one line per request with the handler name and duration, nothing from the request.
- `src/common/exceptions/` and `src/common/filters/` — `RetryableServiceUnavailableException` (a 503 that carries a `Retry-After` value) and `RetryAfterExceptionFilter`, which sends it with the `Retry-After` header. Thrown when TMDB rate-limits the server (RMSTR-56).
- `src/common/pipes/` — `PositiveIntPipe`: `ParseIntPipe` that also rejects 0 and negatives with a 400 (RMSTR-82).
- `src/tmdb/` — the TMDB module: `TmdbService` (`getTitle`, IMDb ID → TMDB Title via `/find`, used by the UPC lookup; `searchTitle`, text → titles via `/search/multi`; `getTVDetails`, a show's season count via `/tv/{id}`, where a TMDB 404 becomes a 404 while `/find` and `/search/multi` keep turning it into a 502), the controller (`GET /search?q=` and `GET /titles/tv/:tmdbId`, RMSTR-82; the latter alone is cached by `CacheInterceptor` for 24 hours in a `KeyvCacheableMemory` store of up to 3000 shows, registered in `TmdbModule`), `dto/` (`SearchQueryDto`: trimmed, at least 2 characters), `types/` (`TVDetails`), `utils/` (`clamp`, used to keep TMDB's `Retry-After` within 1–30 seconds), `mock/` (recorded TMDB search and TV details responses used by the specs). Exports `TmdbService` to `UpcModule`.
- `src/upc/` — the UPC lookup module: controller (`GET /upc/:upc?shape=`), service (cache-first lookup: serves stored editions, otherwise calls UPCMDB and TMDB, normalizes and saves), `normalization/` (`NormalizationService`, the side-effect-free UPCMDB → Edition mapping; `RebuildService`, which rebuilds out-of-date editions from raw JSON), `storage/` (`EditionStore` repository; `TypeORMEditionStore` saves the Title and Edition in one transaction, and finds and updates editions for the rebuild), `types/` (`Edition`, `Title`, `BarcodeShape`, `RebuildSummary`), `utils/` (barcode normalization, `NORMALIZER_VERSION`), `mock/` (recorded UPCMDB and TMDB responses used by the specs).
- `docs/upc-endpoint.md` is the client contract for the lookup endpoint; `docs/search-endpoint.md` is the client contract for title search; `docs/titles-endpoint.md` is the client contract for a TV show's season count; `docs/edition-schema.md` is the normalized schema and mapping rules. If the code and these docs disagree, fix whichever is wrong in the same change.
- Tests: Jest, `*.spec.ts` next to the code. Run them with `pnpm test` from `backend/`. The `test:e2e` script expects `backend/test/jest-e2e.json`, which doesn't exist yet.
- Railway deploys it with the service root directory set to `backend/`.
- Third-party keys live in Railway service variables; locally in `backend/.env` (gitignored; template in `backend/.env.example`). Never commit them.

### Agent config

- `CLAUDE.md` (which imports this file) and `.claude/` (`settings.json`, `commands/`, `agents/`) are shared by Claude Code in the terminal and the Claude agent inside Xcode. Both run from the repo root.
- Xcode's agent keeps its user-level config in `~/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig/`, not `~/.claude/`. Anything that should apply in both places belongs in the repo.
- `.claude/skills/start/` — `/start <ticket>` (e.g. `/start 18`): creates `feature/rmstr-<n>` off an up-to-date `dev` (or resumes it), reads the story from Jira through `atlassian-mcp-server` (description, acceptance criteria, and comments, which often amend the criteria), lays out what each criterion needs in the code, then reviews the owner's changes one criterion at a time until all are met, committing each criterion's changes on the branch once it's met (never pushed). It writes no app code.
- `.claude/agents/ios-designer.md` — the `ios-designer` subagent: designs screens as a Design canvas artifact on claude.ai, following the HIG and SwiftUI's native components, with iPhone 18 Pro, iPhone Duo outer and iPhone Duo inner artboards per screen and variants as tweaks. It writes no app code.
- Inside Xcode, prefer the `mcp__xcode-tools__*` tools (`BuildProject`, `XcodeRead`, etc.) over shell `xcodebuild`.

### Secrets

- iOS API keys go in `ios/Config/Secrets.xcconfig` (gitignored; template in `ios/Config/Secrets.example.xcconfig`), included by `ios/Config/Remaster.xcconfig`.
- They reach code via `ios/Config/Info.plist` (merged with the generated Info.plist) and `Bundle.main.object(forInfoDictionaryKey:)`. Never hardcode keys in Swift.
- The iOS secrets are only the backend location: `REMASTER_BACKEND_BASE_URL` (host name only, as the app always uses `https`) and `REMASTER_LOCAL_PORT` (optional, for a local backend). They reach the app as the `RemasterBaseUrl` and `RemasterLocalPort` Info.plist keys.
- The app no longer calls UPCMDB directly. The UPCMDB key lives only on the backend.
- **Known PoC gap:** the backend accepts requests from any client. App Attest (section 2) isn't in place yet, so nothing stops scripted use of the `/upc` endpoint.

---

## 1. What the app is

An app that helps physical-media collectors manage and upgrade their movie and TV disc libraries.

- The user scans the barcode on a DVD / Blu-ray / 4K UHD case (or searches a title manually).
- The app identifies the release and saves it to the user's library.
- The app tells the user whether a better version exists: Blu-ray, 4K UHD, a Dolby Vision or HDR10+ release, or a steelbook / premium edition.
- The app alerts the user when new editions of titles they own or watch are announced.
- It also works as a general inventory app for a movie and TV collection.

### Target user

- **Segment:** Physical-media collectors upgrading DVD/Blu-ray libraries to 4K, HDR, and premium editions.
- **Persona:** A collector with a few hundred discs who wants the best version of what they own and cares about HDR format and packaging (steelbooks), without creating an account or putting their collection in someone's cloud.
- **Narrative:** "Know what I own, find out when a better version exists, and upgrade before it sells out."

### Why it's different

Existing apps (CLZ Movies, iCollect Movies, Disc Bin, Slipcover, Libib) are inventory-first and account/cloud-based. Disc Bin is the closest: it tracks HDR format and has a want list with preferred formats, but it is account-based and does not proactively detect upgrades. This app's differentiators:

1. **Automatic upgrade detection** (DVD → Blu-ray → 4K → DV/HDR10+, plus steelbooks) as the core feature, not a manual wishlist.
2. **No account; library stays on the device.**
3. **HDR format and packaging treated as first-class upgrade targets.**

---

## 2. Privacy model

**Decided**

- The user's library is stored locally on the device. No account is required.
- The on-device library store is **SwiftData**. Decided 2026-11-19 (RMSTR-14).
- The backend accepts anonymous requests from any client. Requests carry no user or device identifier.
- The server does not group or correlate requests from the same client.
- The server drops client IP addresses and does not read or log them.

**Proposed**

- Ensure the whole hosting stack (load balancer, CDN, host) also has IP/path logging disabled, so the no-logging promise holds end to end. On Railway this means confirming what its built-in HTTP request logs record and whether they can be turned off (RMSTR-10).
- Privacy policy wording: "We don't collect or store what you look up." (A trust-based guarantee; the server could in principle see lookups but is built not to.)
- Optional future upgrade to a structural guarantee: clients download a shared "changes since version X" catalog feed and match locally, so recurring checks never send title IDs.
- Use Apple App Attest (and Play Integrity on Android, if built) so the server can verify requests come from a genuine app without identifying the user, and to prevent scraping of the edition database through the API.
- Multi-device sync via SwiftData/Core Data + CloudKit **private** database (data lives in the user's iCloud, unreadable by the developer).

Any story that sends data off the device must state what is sent and confirm it contains no library contents or identifiers.

---

## 3. Architecture

```
[iOS app]  ── anonymous, attested requests ──▶  [Backend API]
  • barcode scanner / manual search                  • UPC + title lookup
  • local library store (on device)                  • normalization layer
  • local upgrade matching                            • edition database (own schema)
  • local notifications                               • enrichment worker (background)
        ▲                                             • new-editions feed publisher
        └──── new-editions feed (same for all users) ◀┘
```

### Client (iOS app)

- **Decided:** Barcode scan or manual title search; library stored on device; no account.
- **Proposed:** All personal matching (library vs. available editions, alert rules) happens on device. Notifications are local notifications, triggered after the app pulls new data.

### Backend

- **Decided:** Written in **NestJS v12** and hosted on **Railway** (RMSTR-55). Third-party API keys live in Railway service variables, never in the repo. The datastore is **PostgreSQL**, accessed through **TypeORM**, with normalized edition fields stored as columns (not a JSON document); raw source JSON sits alongside them.
- **Decided:** A hosted service that queries TMDB, a UPC lookup service (UPCMDB), and possibly scrapes Blu-ray.com. The edition database is filled **on demand** over time rather than enumerated up front; it will later be crowdsourced. The server runs in the background filling in upgrade data, and clients receive it as it comes in.
- **Decided:** **Cache-style lookup.** The first scan of a UPC resolves it upstream and stores the normalized result; later scans of that UPC are served from the edition database with no UPCMDB call.
- **Decided:** **Keep raw JSON** alongside each normalized record so it can be re-normalized when the mapping improves, without calling upstream again.
- **Decided:** **Fast path on a miss.** Return the basic match (title, poster, scanned format) immediately; fetch upgrade editions in the background and update when ready.
- **Proposed:**
  - **Normalization on the server.** Raw source responses are mapped into the app's own edition schema once, server-side. Clients only ever see the normalized schema.
  - **Seed before launch.** Pre-populate editions for the most popular few thousand titles (TMDB popularity lists) so early users mostly hit cache.
  - **Log every lookup outcome**, including unresolved UPCs ("wanted" list) and records missing key fields (`hdr`, `format`). This log drives the enrichment worker and crowdsourcing priorities.
  - **Enrichment worker** re-checks titles periodically (sooner for frequently scanned titles) and watches release listings for new 4K / DV / steelbook announcements, limited to titles already in the database.
  - **New-editions feed:** one shared feed of newly announced editions. Devices download it (background refresh, plus a silent push sent to all devices when the feed updates) and match locally.

---

## 4. Data sources

| Source                        | Used for                                                                                                | Notes                                                                                                                                                                                                                                           |
| ----------------------------- | ------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **TMDB**                      | Canonical movie/show identity (TMDB ID), posters, metadata, manual search, popularity lists for seeding | Free API. No disc-edition or HDR data. IMDb ID → Title lookup, title search (`GET /search`) and a show's season count (`GET /titles/tv/{id}`) in `backend/src/tmdb/tmdb.service.ts`; matching rules in `backend/docs/edition-schema.md`, search contract in `backend/docs/search-endpoint.md`, season count contract in `backend/docs/titles-endpoint.md`. |
| **UPCMDB** (upcmdb.com)       | UPC → physical release lookup                                                                           | REST API for DVD / Blu-ray / 4K. Returns IMDb IDs, so map to TMDB with `/find/{imdb_id}?external_source=imdb_id`. Called by the backend's `/upc` endpoint (`backend/src/upc/upc.service.ts`).                                                   |
| **Blu-ray.com**               | Richest edition data: HDR format, steelbooks, region, distributor, release dates                        | No public API. Scraping may violate terms of service, risks IP blocks, and breaks when HTML changes. Proposed: ask about a data license first; if scraping, do it centrally with aggressive caching. Third-party paid wrappers exist.           |
| **FlatpanelsHD UHD database** | 4K titles with HDR format and 4K vs. 2K digital intermediate                                            | Strong seed for the 4K/HDR upgrade layer. Ask permission before use.                                                                                                                                                                            |
| **TheDiscDB**                 | Cross-reference only                                                                                    | Open, community-run, ripper-oriented (disc hashes, track layouts), not retail editions. Treat as a possible partner, not an automated source.                                                                                                   |
| **Crowdsourcing** (later)     | Filling gaps, corrections                                                                               | See section 6.                                                                                                                                                                                                                                  |

### Observed UPCMDB quirks

Raw UPCMDB records do not share a consistent schema; fields vary record by record (it appears to merge different upstream sources). Recorded responses live in `backend/src/upc/mock/`. Seen so far:

- **Two record families.** Rich records (Blu-ray.com style) have real booleans, `hdr`, `discs`, `playback`, `packaging`, `releaseDate`, `resolution`. Thin records (OMDb style) have `"null"` strings, `type`, `altYear`, and no disc, HDR or packaging details.
- Booleans arrive as both real booleans (`"steelbook": true`) and strings (`"collectors_edition": "true"`, `"limited_edition": "null"`). `slipcover` can also be descriptive text ("Slipcover in original pressing").
- Format values are inconsistent (`"4KUHD"`, `"UHD4K"`, `"BLURAY"`, `"DVD"`).
- Some records have no `hdr` field at all; others have `"hdr": "Dolby Vision, HDR10"` as a comma-separated string.
- Numbers and dates are strings, in more than one format (`"runtime": "297"` vs. `"90 min"`, `"releaseDate": "Dec 03, 2024"`). Thin TV records give the runtime of one episode, rich ones the total.
- The `discs` format labels don't reliably show combo packs ("4K Ultra HD | Blu-ray Disc" can mean two 4K discs); the per-disc regions in `playback` do.
- Movie vs. TV comes from `type`, `omdbType` or `seriesInfo`, and some records have none of them. `imdbID` is also missing on some records.
- Misspelled keys exist (`metacricitUrl`, alongside the correct `metacriticUrl` on other records).

Example records: _WandaVision: The Complete Series_ 4K collector's edition (rich: HDR10, steelbook, two 4K discs), _Loki: The Complete Second Season_ 4K steelbook (rich: Dolby Vision, HDR10, region free, but no `imdbID` or type), _Barnyard_ Blu-ray (thin). When first scanned in the PoC, WandaVision came back thin with no `hdr` field, so UPCMDB records can gain fields over time.

Decode defensively, key decoding off real responses rather than docs, and log any response that fails to decode. The normalized schema and the full mapping rules are in `backend/docs/edition-schema.md`.

---

## 5. Data model

**Proposed:** Model editions, not just titles. Upgrades happen at the edition level (e.g., a 2017 4K in HDR10 only vs. a 2024 remaster with Dolby Vision vs. a steelbook).

```
Title (keyed by kind + TMDB ID, since TMDB IDs are only unique per kind; movie or TV)
 └── Edition
      ├── upc / ean (one or more)
      ├── format: DVD | Blu-ray | 4K UHD          (enum, normalized)
      ├── hdr: [HDR10, HDR10+, Dolby Vision]      (set, may be unknown)
      ├── packaging: steelbook, slipcover, memorabilia (each true / false / unknown; all false = standard case)
      ├── disc contents (e.g., 4K + Blu-ray combo)
      ├── distributor, region, retailer exclusive
      ├── release date, announced/preorder status
      ├── audio, video specs (optional)
      └── provenance per field: source + last checked date
```

On-device library entries reference an Edition (or a Title + format when the exact edition is unknown).

### Releases, editions and copies

**Decided** 2026-11-28 (RMSTR-75 to RMSTR-80):

- A **Release** is the physical package, identified by its barcode: packaging, distributor, region and the discs in the case.
- An **Edition** is one title within a release, with the discs that belong to it and their specs. Most releases hold one edition. A box set with several movies (The Dark Knight Trilogy, a 4-movie Shrek collection) holds one per title.
- A multi-season TV set is **not** multi-title: it's one edition of the show that covers several seasons.
- On the device, a **copy** is "I own this edition of this release". A title can have several copies (Shrek in the 4-movie collection and the standalone Dolby Vision disc), each with its own barcode. A TV copy records the seasons it covers.
- **The Library grid lists titles**, one card each, however many copies are owned. The title's detail page shows how it's owned: each copy with its barcode, formats, HDR and packaging. A barcode from a multi-title release links to that release's page, which lists everything else in the package.
- **Box sets:** the `/upc` `editionFlags.boxset` flag pre-sets a "This is a box set" switch on the confirm sheet, and the user can always turn it on. The user picks the titles in the set and can say which discs belong to which title. Without that, every title owns every format in the set.
- **Removing one title's copy from a box set keeps the set** and the other titles' copies; deleting the release removes the copy from every title in it.
- **The title page** (decided 2026-12-05, RMSTR-75 and RMSTR-63): one section per copy, listed best first (highest format, then best HDR) with a Sort Copies toggle to newest first (in the toolbar; on iPhone Duo, in the toolbar rail). Each copy has an Edit button in its section header that opens its edit sheet, where its details can be filled in and the copy deleted. Packaging is its own row, separate from Edition (a steelbook is packaging), and holds one or more values, matching the backend's flags: Standard case (all false), Steelbook, Slipcover, Memorabilia / collector's box, or Unknown. A detail that isn't known, such as HDR or packaging, reads "Unknown" and can be filled in; a value the user entered is marked "Entered by you" in text, not colour.
- **Shelves belong to copies**, not titles, so a title can sit on more than one shelf (RMSTR-26).
- **Each copy can record where it was bought** ("Bought in", defaulting to my region). Region filters and alerts use my region plus every region I've bought copies in ("Also regions I've bought in", on by default; RMSTR-44, RMSTR-33). There's no separate player-region filter. Worked out on the device; never sent.
- **Upgrade check per title, against the best copy owned.** A new edition of one title in a set flags that title. A new edition of the whole set flags each title in it.
- **The split stays on the device in MVP.** The backend still keys `editions` by barcode. Storing several editions under one release on the server is R2 (RMSTR-80), and it only learns a split through opt-in submissions (§6).

**Upgrade check (on device):** for each owned title, compare its best owned copy against available editions and flag anything with a higher format, a better HDR type, or (if the user wants it) premium packaging.

### Open modelling questions

- **Combo packs:** a 4K + Blu-ray set means the user owns both formats; upgrade logic must account for this. Box sets build on this: a title's formats are those of its assigned discs.
- **Upgrades per TV season:** the model records season coverage per copy, but upgrade checks treat a show as one title for now.
- **Region:** avoid alerting users about region-locked or overseas-exclusive releases they can't easily buy.

---

## 6. Crowdsourcing (later release)

**Decided:**

- After initial data collection, future information can be crowdsourced.
- When a lookup comes back thin (missing HDR, packaging, disc details, etc.), the user can fill in the missing fields. Those edits are stored **on the device** with their library entry. Ships in **MVP**.
- An **opt-in setting** forwards those user-supplied edition facts to the backend datastore. It is off by default. Submissions are anonymous and contain only UPC + edition facts, never anything about the user's library. Ships in **R2**, alongside failed-scan submissions.
- **Conflicts:** if the server later has data for a field the user filled in, the user's value stays. The app offers the server's value as an update the user can accept.

**Proposed:**

- A failed scan is also a trigger: when a UPC doesn't resolve, ask the user to confirm title, format, and packaging, and (if opted in) submit the mapping.
- An edit is accepted only after several independent submissions agree.
- Users can report wrong data.

---

## 7. Alerts

**Decided:** Alerts when new editions come out, including steelbook availability.

**Proposed:**

- Users can keep an on-device **watchlist** of titles they don't own yet.
- Alert filters: only 4K, only Dolby Vision, only steelbooks, only my regions (my region, plus the regions I've bought copies in if I switch that on; Decided 2026-11-28).
- Steelbooks sell out fast (often retailer-exclusive, region-locked), so they need more frequent scraping and prompt delivery. iOS background refresh is unreliable for this; a silent push to all devices when the feed updates wakes the app promptly without revealing anything.
- Later: price-drop alerts via on-device polling.

---

## 8. Release plan (from the user story map)

The story map backbone (user activities, left to right): **Catalog my collection → Find upgrades → Decide and upgrade → Track new releases → Keep my data right.** ⚙ = server / behind-the-scenes task.

### MVP — scan, catalog, see upgrades

| Activity              | Step                   | Tasks                                                                                                      |
| --------------------- | ---------------------- | ---------------------------------------------------------------------------------------------------------- |
| Catalog my collection | Scan a disc            | Scan barcode with camera · ⚙ Look up UPC via UPCMDB, normalize & cache · Confirm match and save to library · Batch scan mode for a whole shelf · Add a box set with several titles · Assign a box set's discs to its titles |
|                       | Add without a barcode  | Search title manually (TMDB) · Pick the format I own                                                       |
|                       | Browse my library      | Grid of posters, stored on device · Filter by format (DVD / BD / 4K) · One card per title, with every copy in its detail · See what else came in a box set · TV seasons per copy |
| Find upgrades         | See what's better      | Upgrade badge when a higher format exists · ⚙ Seed editions for popular titles                             |
|                       | Review my upgrade list | List of every upgradeable title                                                                            |
| Decide and upgrade    | Record the upgrade     | Replace owned edition with the new one                                                                     |
| Keep my data right    | Handle a failed scan   | Fall back to manual search · ⚙ Log unresolved UPCs                                                         |
|                       | Fix thin data          | Fill in missing edition details on device                                                                  |

### Release 2 — editions, alerts, contributions

| Activity              | Step                   | Tasks                                                               |
| --------------------- | ---------------------- | ------------------------------------------------------------------- |
| Catalog my collection | Scan a disc            | ⚙ Several editions under one release barcode |
|                       | Add without a barcode  | Pick the exact edition (steelbook, collector's)                     |
|                       | Browse my library      | Search & sort · Collection stats                                    |
| Find upgrades         | See what's better      | Show HDR type (Dolby Vision / HDR10+) · Show steelbook availability |
|                       | Review my upgrade list | Filter by upgrade type (4K, DV, steelbook)                          |
| Decide and upgrade    | Compare editions       | Edition detail: discs, audio, HDR, packaging                        |
|                       | Buy the upgrade        | Link out to retailer                                                |
|                       | Record the upgrade     | Mark old copy kept / sold / donated                                 |
| Track new releases    | Build a watchlist      | Add titles I don't own yet                                          |
|                       | Set alert preferences  | Choose alert types (4K, DV, steelbook) · Set my region              |
|                       | Get notified           | ⚙ Publish new-editions feed · On-device match + local notification  |
| Keep my data right    | Handle a failed scan   | Submit UPC → edition anonymously (opt-in)                           |
|                       | Fix thin data          | Share my filled-in details anonymously (opt-in)                     |
|                       | Protect my library     | Export / back up library (JSON)                                     |

### Future — nice to have

| Activity              | Step                   | Tasks                                                     |
| --------------------- | ---------------------- | --------------------------------------------------------- |
| Catalog my collection | Scan a disc            | Identify disc from cover photo                            |
|                       | Add without a barcode  | Import from CLZ / other apps (CSV)                        |
|                       | Browse my library      | Shelf / location tags                                     |
| Find upgrades         | See what's better      | Filter by my region · Flag native 4K vs. 2K upscale       |
|                       | Review my upgrade list | Rank by how big the upgrade is                            |
| Decide and upgrade    | Compare editions       | Current prices across retailers                           |
|                       | Buy the upgrade        | Price-drop alerts                                         |
| Track new releases    | Get notified           | ⚙ Silent push for preorders & sell-outs                   |
| Keep my data right    | Handle a failed scan   | Report wrong data · ⚙ Accept edits when submissions agree |
|                       | Protect my library     | iCloud sync via CloudKit private DB                       |

### Known gaps to consider

- **First-run experience** with an empty library (RMSTR-20). Batch scan moved up to MVP (RMSTR-15) so a first session of scanning a shelf feels fast.
- **Combo packs** (see section 5). Box sets and TV seasons are settled in section 5's "Releases, editions and copies".
- **A re-matched disc can end up a show with no seasons:** Find This Title on an unmatched disc's page can match it to a TV show, and `LibraryService.updateTitle` doesn't ask for seasons, so the copy reads "Unknown" and isn't counted. RMSTR-79 dropped the "set seasons later" prompt for copies saved before seasons were tracked (2026-12-17: the app isn't released, so none exist), which would have covered it; asking for seasons after such a match is a follow-up.

### Deferred decisions

Left out of the box set and TV season stories (2026-11-28) to decide later. Each needs a release slot and, where noted, backend work.

- **Add a box set without a barcode:** build a set from title search alone, for sets with a missing or unreadable barcode. Today a box set always starts from a scan (RMSTR-76).
- **Pre-fill a box set's titles from TMDB collections:** when `editionFlags.boxset` is set, suggest the titles from TMDB's collection resource (e.g. "The Dark Knight Collection") instead of the user searching for each. Needs a backend endpoint; could ship with or before RMSTR-80.
- **Upgrade checks per TV season:** a new 4K release of season 2 should flag season 2, not the whole show. Today a show is checked as one title (RMSTR-79). Needs per-season editions in the feed.
- **Show "all 9 seasons" and the missing seasons:** the backend serves a show's TMDB season count (`GET /titles/tv/{tmdbId}`, RMSTR-82, MVP, Sprint 5, decided 2026-12-13; cached in memory for 24 hours, not stored in the database), but RMSTR-79 uses it only to size the season picker. Using it on the card or title page is still to decide.
- **Smarter pre-fill text for title search:** strip retail noise ("Complete Series 4K", "Trilogy", "Steelbook") from the retail title before it pre-fills search (out of scope in RMSTR-74).
- **Per-disc audio and video specs:** box set discs carry only the edition's specs; per-disc specs aren't modelled (RMSTR-77).

---

## 9. Guidance for writing stories

- Write stories from the collector's point of view: _As a collector, I want …, so that …_
- Each story gets testable acceptance criteria (Given / When / Then is fine).
- Tag each story with its **release** (MVP / R2 / Future), its **activity** and **step** from the map, and whether it is **client**, **server**, or both.
- Split server work (⚙) into its own stories or sub-tasks rather than hiding it inside a UI story.
- For any story that sends data off the device, include an acceptance criterion confirming no library contents or identifiers are sent and nothing is logged.
- Where a story depends on a **Proposed** decision, say so in the story so it can be revisited.
- Prefer thin vertical slices that deliver something usable end to end.

---

## 10. Glossary

- **Double dip:** collector slang for buying a movie you already own again in a better edition.
- **4K UHD:** Ultra HD Blu-ray disc format (2160p).
- **HDR10 / HDR10+ / Dolby Vision (DV):** high-dynamic-range formats. HDR10 is the baseline; HDR10+ and Dolby Vision add dynamic metadata and are common upgrade targets.
- **Digital intermediate (DI):** the master a release is made from. A "2K DI" 4K disc is upscaled; a "4K DI" is native 4K.
- **Steelbook:** metal case premium packaging, often limited and retailer-exclusive.
- **Combo pack:** a release containing multiple formats (e.g., 4K + Blu-ray).
- **Box set:** a release holding several titles under one barcode (e.g., a movie trilogy). A multi-season TV set is one title covering several seasons, not a box set in this sense.
- **Release:** the physical package you buy, identified by its UPC: packaging, distributor, region and the discs in the case. Holds one edition per title.
- **Edition:** one title within a release (format + HDR + its discs and specs). Most releases have one; a box set has one per title. The backend's `editions` table and the `/upc` response still use one edition per barcode until RMSTR-80.
- **Copy:** on the device, one edition of one release that the user owns. A title can have several copies.
- **UPC / EAN:** retail barcode numbers on the case.
