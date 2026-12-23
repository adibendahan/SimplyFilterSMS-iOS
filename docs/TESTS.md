# Testing

How tests are written here and the traps around them. The test names say what each test covers.

**Zero flaky or broken tests:** a failing test is fixed or deleted the day it's found, never documented as "known".

---

## Running

- Unit tests: the `Tests` target, through the app scheme with Xcode's MCP.
- From the command line, use the `Tests` scheme. Running the app scheme's test action can fail to load an unsigned `Tests.xctest`.
- UI tests are two schemes: `Scenario Tests` for the main flows, `Regression Tests` for every screen's functionality. Both take long, so ask before running either.
- App Store screenshots: `Extras/screenshots.sh` captures to `Extras/screenshots/<version>/captures/`, `Extras/store-screenshots.sh` frames it into `<version>/store/` (`--set-latest` on either points `Extras/screenshots/latest` at that version), and `cd Extras && fastlane upload_screenshots` uploads `latest/store` (fastlane runs from `Extras/`, where its folder is). Upload `store/`, never the raw captures.
- **Apple's device frames are never committed.** Their license forbids redistributing them and the repo is public: they live in the git-ignored `Extras/local/bezels/` (`store-screenshots.sh --list` names the files). Apple's marketing guidelines require them as-is: no added shadow, reflection or tint.
- Each frame's screen opening is exactly the capture's size, and `frame.html`'s `screenOrigin` and `screenRadii` are measured from the frame's transparent pixels. A new frame is measured the same way; a guessed radius lets the background or the capture's corners show around the screen.

---

## Unit tests

- **Swift Testing, one test at a time.** Suites share `UserDefaults.standard`, `NotificationCenter.default` and `SimplyFilterSMSShortcuts.appManager`, so every scheme that runs `Tests` keeps `parallelizable = "NO"`. Only performance tests stay XCTest: Swift Testing can't measure.
- **Test names are plain sentences in backticks** saying what should happen, in the app's own words (`` `Allow filters beat Block All Unknown` ``), never the name of the method under test.
- **One mock per protocol** in `Tests/Mocks/` (`mock_*`). Each method has a call counter and an optional closure for its result; `resetCounters()` clears them. Tests assert both the result and the call counts.
- `mock_PersistenceManager` and `mock_MessageEvaluationManager` wrap a real in-memory store, so tests can create real Core Data objects through `context`.
- **In-memory stores never sync** (`cloudKitContainerOptions = nil`). With CloudKit mirroring on, a save in an isolated test run throws `No eligible connection available`.
- `FilterListsFlowTests` is the one end-to-end AI Filtering test: real refresh, real store, real evaluation, with only the download mocked. It's what catches the refresh and the extension disagreeing on how lists are stored (e.g. their URL keys).
- `HTTPServiceTests` stub `URLSession.shared` with a `URLProtocol` that only answers `filters.example.com`, registered in `init` and removed in `deinit`, so nothing else in the run is intercepted.

---

## UI targets

- `UI Test Kit/` is compiled into `Scenario Tests`, `Regression Tests` and `Screenshots Automation`: identifiers, waits, the launch, the shared `Screen` moves and the menu items. `Scenario Kit/` holds the screens and support shared by `Scenario Tests` and `Regression Tests`; it stays out of `Screenshots Automation`, whose own screens have the same names.
- The `-Testing` launch argument makes `AppManager` reset defaults and the store, seed empty AI lists for all 10 languages, and silence the inactivity notification ask.
- **Temporary workaround, re-check on every new Xcode:** every UI suite (scenarios and screenshots) carries `@Suite(.pauseBeforeTest)`. Xcode 27.3 starts the next Swift Testing UI test while it's still closing the previous one, then cancels that test's waits, so it fails at random places after 0.2, 20 or 30 seconds. After each Xcode update, run two scenarios back to back without it; once they pass, delete it.
- Scenarios, screenshots and the kit use `try #require`, never `#expect` or `XCTAssert`: a test must stop at its first failure, and a screenshot is only delivered because nothing before it failed.
- `-DebugData` (with `-Testing`) also loads the debug data set (`DebugDataManager`) without the screenshot setup. Scenarios that only need existing filters launch with it (`.sampleFilters`) instead of adding them through the UI.
- Every scenario launch turns on the regression probe (`-RegressionProbe`). `-Offline` makes the network monitor report offline, and `-FakeStore` makes a tip purchase succeed without the App Store (both debug only). Xcode applies a scheme's StoreKit file only on Run, never on Test, so a UI test's app gets Apple's sandbox, or whatever an earlier run left on that simulator.
- **Every regression scenario ends on Home with `try app.finish()`:** no screen ViewModel left alive, no screen started more often than the test opened it, no error logged. A screen helper that opens a screen records it (`recordOpening(of:)`), or the check reports an extra start. Allowed to remain: Home, its search and the toast window; on iPad the screen left in the detail column, counted up to twice (Home builds the detail screen on every redraw; `@State` keeps the first ViewModel, while the latest view value holds the copy its last redraw built until the next one); and the rows of one list, because a SwiftUI `List` without `selection:` keeps its cells after its screen is popped, until the next push (iOS 27.3).
- **iOS 27 drops identifiers on submenu items:** `openFilterTool` taps the item's SF Symbol (`FilterTool`), which keeps its identifier and works in every language.
- A SwiftUI `Toggle` is a `Switch` containing an unlabeled `Switch`: count switches by identifier, never with `app.switches.count`.
- SwiftUI lists don't create off-screen rows; an element below the fold doesn't exist until it's scrolled to.

## Adding or changing a screen's regression tests

- **Same change as the screen.** A new screen gets a type in `Scenario Kit/Screens/` and scenarios in `Regression Tests/Scenarios/`. A changed one also needs a search for its old identifiers and texts in every UI target, including its App Store shot.
- **Register its ViewModel for `finish()`:** the helper that opens it calls `recordOpening(of:)`. If it opens beside Home on iPad, add it to `Probe.detailColumnViewModels`; if its rows have their own ViewModel, add that to `Probe.rowViewModels`. A missed detail screen fails on iPad only.
- **Cover what a person does there:** each action, every way in (Home, menu, search), and the empty state. After a change, leave, reopen and check it stuck, and check what Home says about it.
- **Check the result, not the tap.** A step that only taps passes even when nothing happened.
- **Find elements by identifier,** and give a row's toggle and button separate ones.
- **Ask to run the new or changed scenarios on iPhone and iPad.** Until they've run, report them as "compiles, not run".

## Screenshots (`Screenshots Automation`)

- **Temporary workaround, re-check on every new Xcode:** XCUITest captures the unfolded iPhone Duo one pixel short (2852 × 2006, Xcode 27.3), while App Store Connect requires exactly 2853 × 2007, so `ShotDevice.stretchedPixelSize` stretches it. After each Xcode update, run one unfolded Duo shot with the stretch removed; once it comes out 2853 × 2007, delete the stretch.
- `Extras/screenshots.sh` sets each simulator's **system** language and reboots it, so the status bar and right-to-left layout match a real device. An app-only language (`-AppleLanguages`, test plan languages) leaves the status bar left-to-right.
- One test per shot in `AppStoreShots`, each from a fresh launch with `-Testing -ScreenshotData`, finding elements by identifier only: the shots run in 11 languages. The script reads Swift Testing's own log lines (`Test home() passed after`), so the tests keep plain names, without a display name. A new shot is a test, a `Shot` case and a row in the script's `SHOTS`.
- `-ScreenshotData` (debug only) loads the sample data, downloads the production catalog and drops every toast. The seeded lists are marked a week old, or the download is skipped as already done today. Without the fed lists, the seeded AI lists are empty, so a shot of them waits for the download, or it shows no rule counts.
- The test itself writes each shot to the folder in `SCREENSHOT_DELIVERY_FOLDER` (passed as `TEST_RUNNER_SCREENSHOT_DELIVERY_FOLDER`), so `capture(_:)` is always the test's last line; run without it, a shot exists only as an `.xcresult` attachment.
- The script downloads the production catalog and its lists once per run and passes the folder as `TEST_RUNNER_SCREENSHOT_FILTER_LISTS`; the app seeds them instead of downloading. The script's `CATALOG_URL` must match `URL.filterListCatalogURL`.
- Shot 09 subscribes to two made-up lists per language from `simply-filter-sms/screenshots/<language>/` on S3, rebuilt from `Extras/test-data/screenshots/`.
- The keyboard closes with Return (`"\n"`); tapping elsewhere doesn't.
- iPadOS 26+ simulators start in windowed mode (a resize grabber, the app name in the status bar). The script turns off `SBChamoisWindowingEnabled` and `SBMedusaMultitaskingEnabled` on the iPad.
- Never pass a date to `simctl status_bar --time`: the status bar then shows that date in English in every language, and it sticks until `status_bar clear`. The script clears it and sets only `9:41`, so the date is the day of the run, in the simulator's language.
- On the iPad simulator, `app.keyboards` doesn't see the on-screen keyboard. Close it by pressing Return in the focused field and checking the field lost focus (`hideKeyboard(from:)`), never by looking for the keyboard.
- A tap that lands while a view animates in can be dropped and leave the field without focus. `type(_:into:)` waits for focus and taps again; on Test Your Filters, wait for the verdict before moving to the next field.
- On the iPad, a field that still has focus when its sheet scrolls it out of view keeps the app from ever reporting idle, and every later step waits 60 seconds. Subscribe from URL does this once the list loads, so shot 09 types the address with Return (`url + "\n"`) to drop focus first.
- **The iPhone Duo is never rotated.** Its orientation follows the folded phone, and unfolding opens it sideways like a book: folded gives the outer display tall (1398 × 2034), unfolded gives the inner display wide (2853 × 2007) with the sidebar beside the detail. Unfolded "landscape" makes the inner display tall and hides the sidebar.
- **The tests fold the Duo themselves** (`XCUIDevice.shared.hinge`), to the screen the script names in `TEST_RUNNER_SCREENSHOT_DEVICE`. Capturing a display that's off fails the test, so a shot only ever captures `XCUIScreen.main`, which follows the fold.
- **The Duo's folded and unfolded shots share one App Store Connect set of at most 10** (`APP_IPHONE_DUO`); fastlane skips everything past the tenth. Each Duo shot is taken on one screen only: Home folded, the rest unfolded. The store images are named by device (`duo-01-home.png`), because fastlane orders a set by file name.
- On the iPhone Duo, gestures at screen coordinates (`app.coordinate(…)`, `app.swipeUp()`) go to the folded display even while it's unfolded, and do nothing. Gesture on an element instead. Both Duo displays are short enough that Home's lower links are off screen: reach them with `reveal(_:)`, which swipes the Home list itself along the margin beside its rows, on the side away from the sidebar's divider: since iOS 27.3 a drag that starts next to the divider doesn't scroll the list. An element's own `swipeUp()` starts below its center, which lands on the short-sender row's "Change" button in some languages; that button takes the drag and the list never scrolls.
