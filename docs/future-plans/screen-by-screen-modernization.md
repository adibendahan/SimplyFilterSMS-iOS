# Screen-by-screen modernization, behind regression tests

Goal: every screen on Apple's current APIs and conventions, with no change in behavior. Each screen first gets regression tests that cover it edge to edge, passing on the old code; then it is rewritten in one pass; then the same tests must pass again. Not started; nothing here is approved beyond writing the plan.

## Waiting for the owner (overnight 2026-12-19)

Decisions I couldn't make alone. Each one says what I did in the meantime.

1. **Bug in the app, found by Filter Tester's test: with an allow filter that matches phone numbers, testing a message without a sender always says Allowed.** Leaving the sender blank tests the message with a made-up 12-digit sender (`MessageEvaluationManager.bodyOnlySender()`). It picks the first candidate that comes out allowed, but an allow-filter match also counts as allowed. With the sample data's allow filter `^\+?[0-9]{7,15}$`, every candidate matches it, so the allow filter wins before the message is checked: "Get a quick loan" with no sender says Allowed, while with sender "Shop" it says Junk. Siri's "check a message" uses the same path. Moved to `docs/future-plans/bugs.md` (2026-12-20): the owner put it off. Meanwhile Filter Tester's test checks the blank-sender path with the Links rule, which looks only at the message.

2. **Not a bug (2026-12-21): Tip Jar from a link only looked like it needed two closes.** The test's link relaunched the app, and a test launch starts as a first run, so Enable Filtering opened first and Tip Jar after it (the app's log shows `enableExtension` then `tipJar`). The first close closed Enable Filtering. That's the intended order: first run before a launch link. A scenario now checks that order (Tip Jar's coverage, 2026-12-21).

3. **Bug in the app, found by Stay Reachable's test on iPad: a list left open in the right column doesn't refresh when another screen changes its filters.** The Allow List stayed open from the test's first step, Stay Reachable then added "Levi" and removed "Herzl", and the list still showed only "Dana" while Home's sidebar said "2 filters" (seen in the run's recording). On iPhone the list is opened again, so it's fresh. Fixed in the Filters rewrite without waiting: the list refreshes on `.filtersStateChanged`, the broadcast every filter save already posts, the same way Home refreshes. Check on the phone that editing a filter in its row and deleting rows still look right.

4. **Fixed 2026-12-21: Filter Editor kept one ViewModel alive per filter saved with its options shown.** The debugger's reference chain: editor ← its `@State` storage ← the four pickers' bindings ← SwiftUI's state for the `ForEach` inside `GlassPicker`'s `.accessibilityRepresentation` (the VoiceOver stand-in from `8aec7fb`), which SwiftUI never frees. Removing the stand-in: 0 alive; with it: 2. Kept the stand-in and gave it its own `@State` selection, synced both ways with `onChange`, so the stuck part no longer reaches the editor. New scenario: *Closed editors leave nothing behind after saving with every option shown* (passes on iPhone and iPad). Filter Editor and Filters scenarios pass.

5. **Done 2026-12-22: Home's search is on `@Observable`.** See question 10 and the rewrite's departures.

6. **Your phone check before the rewrite and Swift 6 are committed** (all uncommitted; the tests are committed in `ccf67de`). Everything passes on both simulators, but nothing was seen on a real screen. Worth a look: Community Lists (pull to refresh, the Add sheet's keyboard and preview reveal), Filter Tester (a verdict about a second after typing stops), Report Message (thanks, then closes), Export/Import preview (Select None/All), Stay Reachable (first field focused), Filter Editor (focus, the regex test field sliding in), Filters (edit a row, delete rows, the new-filter dot; on iPad a list left open now updates), Enable Extension, Home (rule toggles, sheets, iPad sidebar, search), Tip Jar (Swift 6 touched its manager). The rewrite alone, without Swift 6, is saved as a patch at `/private/tmp/claude-501/s/524235198557/scratchpad/rewrite-10-18.patch`.

7. **Decided 2026-12-22: Community Lists' rows stay in memory after leaving, until the next screen is pushed.** Two small row objects, no work running, held by iOS 27.3 (see the overnight section below). Releasing them needs a `selection:` on the `List`, which turns Edit mode's delete buttons into selection circles. The closing check keeps its allowance.

8. **Decided 2026-12-22: Stay Reachable's language sections get a small red trash icon.** Remove Language sat below the menu's hundreds of languages. It is now a small icon opposite the language menu, which only changes the language. A section with saved filters asks first, in a short sheet (`RemoveLanguageSheet`). Delete there removes those filters at once, except one another language also uses; before, removing left them in the Allow List. Approved on the phone 2026-12-22; its tests haven't run yet.

9. **Decided 2026-12-22: the accessibility audit's 124 findings are all fixed in a later branch.** The list is in `docs/future-plans/accessibility-audit.md`.

10. **Answered 2026-12-22: search's autocomplete was broken in the app, 4.0.6 included** (owner checked the released version too). The completion was set while the field was still delivering the keystroke, and the field then wrote the typed text back over it. Setting it after the keystroke wasn't enough: SwiftUI applies `.searchable` text and `.searchSelection` in separate steps, and the field's own cursor report between them drops the selection, so the next letter lands mid-word ("Biitcoin"). The field now inserts and selects the addition in one step (`SearchFieldCompletion`), and `.searchSelection`, where the old `@Observable` crash was, is gone. New regression test: `Typing the start of a recent search completes it` (fails on the two-step version). Works on the owner's phone; not yet run on iPad.
11. **To check in the later test runs (owner, 2026-12-22): Block List can stop responding after a physical key press.** On the iPhone 18 Pro simulator, a letter typed on the Mac keyboard in a row left the edit open: Return and about 30 taps did nothing, and tapped rows only went gray. Leaving the screen ended the edit and saved it. Both stuck edits followed a key press; the two without typing ended normally. Not reproduced on "Claude Tests", where the tapping tool sends no real key press; there an edit typed on the on-screen keyboard ended normally. Every touch reached the app's main window, so the toast window is ruled out. Cause unknown, and not proven to be this branch: 4.0.6 was only tried on a phone with the on-screen keyboard. Next: a temporary UI test that presses one real key (`typeKey`) in a row and then taps another row, on this code and on 4.0.6. If only this code fails, start with FiltersView's `$model.weak(…)` edit mode.
12. **Done 2026-12-22: the owner's check of the overnight leak fixes** (Block List, AI Filtering, Community Lists, Allow by Country). All fine after the Community Lists animation fix; only question 11 is open. The tests for everything changed on 2026-12-22 haven't run yet.

## Overnight 2026-12-21: the closing check and the leaks it found

Every scenario now ends with `try app.finish()`. Each leak below was traced with the debugger's reference chain (a test holds the app on Home while `heap` and `ptr_refs` walk who holds the leftover ViewModel) and fixed at that holder:

- **Filters (Block list, Allow list):** two holders. (1) `.environment(\.editMode, $model.editMode)`: the environment copies the binding into UIKit's trait storage, which outlives the screen. Now `$model.weak(\.editMode)` (`View Layer/Support/WeakBinding.swift`); Community Lists uses the same line. (2) The toolbar's Edit and Add menu buttons: UIKit keeps a menu's actions after the screen closes. Now `{ [weak model = self.model] in … }`.
- **Filters, from the full run:** after adding a filter, the editor sheet's `item:` binding (`$model.addFilterViewModel`) is still held by SwiftUI's sheet presenter once the sheet closes, keeping Filters' ViewModel. Now `$model.weak(\.addFilterViewModel)`. A weak `onDismiss` alone didn't release it. Community Lists' Subscribe sheet passes with a plain `$model` binding, so I left the other sheets as they are.
- **Country List, iPad only, after searching:** two holders, both needed. The country rows' buttons captured `self` (now a `static` row builder with a weak ViewModel, like AI Filtering), and the search field's text binding is kept by SwiftUI's search state after the sheet closes (now `$model.weak(\.searchQuery)`). The weak binding alone didn't release it, because the rows still held the ViewModel; the walk after the row fix showed the binding as the only path left. The close button now captures only `dismiss`.
- **Not a leak, iPad:** Filters showed `alive 2, started 1` with its screen still in the right-hand column. Home builds the detail screen with `screen.build()` on every redraw; `@State` keeps the first ViewModel, and the latest view value holds the never-started copy until the next redraw. At most one copy, gone when the screen leaves the column. The closing check now allows the detail screen up to twice.
- **AI Filtering:** three holders, found one after another: the language switches' `Binding(get:set:)`, the "Improve AI Filtering" row button and pull to refresh. All three capture `self`, which holds the ViewModel. Now they capture `[weak model = self.model]`, and the rows' `ForEach` gets plain values (names, counts, highlight) read before it, not `self`.
- **Community Lists:** the screen's ViewModel had the same holders: the row expand binding, Subscribe from URL, pull to refresh, the delete handler and the rows' builder. Fixed the same way. Its two row ViewModels still stay alive after leaving, and that's SwiftUI, not us: **on iOS 27.3 a `List` without `selection:` keeps its cells after its screen is popped, until the next push**, and each cell holds its row view, which holds its row ViewModel. Proven step by step on a stripped-down Community Lists: still kept with no toolbar, header, switches, pull to refresh or collapse tracker, and with plain-text rows. Kept with `List { ForEach(rowModels) { CommunityListRowView } }`, released with the same list plus `List(selection: .constant([]))`. That is why Filters (which has `selection:`) releases its rows. Pushing another screen releases them; a sheet doesn't. The closing check now allows the rows of one list to remain once their screen is gone (`Probe.leftovers`); rows of two lists, or a screen left alive, still fail. See question 7.
- **A crash in the probe I caused in `548d452`:** that commit made `BaseViewModel`'s `isolated deinit` record into the probe directly instead of through `recordFromAnyThread` (a main-actor `Task`). When SwiftUI releases a ViewModel in the middle of a view update (Stay Reachable's sheet closing), the probe then changed an observed value inside that update and SwiftUI aborted (`AG::Graph::value_set` precondition; two crash reports, 05:07 and 05:09). Debug builds with `-RegressionProbe` only. Restored the deferred call; the deinit stays `isolated`.
- **Test endings:** six AI Filtering and Community Lists scenarios ended on their screen; they now leave first. The `aliveAfterLeaving` baselines that hid these leftovers are gone.

## Left for later (owner, 2026-12-21)

- **Home search is on `@Observable` since 2026-12-22**, together with the autocomplete fix (question 10). It builds; its tests haven't run on the converted code yet.
- **The toast overlay stays `ObservableObject`** (`OverlayWindowModifier.ViewModel`, `ToastView.ViewModel`): not a screen, set up before any view appears. Its own pass, with toast scenarios before and after.
- **Testing a message without a sender**: in `docs/future-plans/bugs.md`.

## The loop, per screen

1. **Cover it.** Write the screen's regression scenarios (below) and its trap expectations. Run them on the old code, iPhone and iPad, until they pass on every run. A test that fails even once for no reason is fixed before going on (zero flaky tests).
2. **Commit the tests alone.** The commit shows the tests passing on the old code.
3. **Rewrite.** Every old convention in the screen at once (see *What a rewrite changes*). Its unit tests change with it.
4. **Prove it.** Unit tests, then the screen's regression scenarios on iPhone and iPad, with every trap at its expected value.
5. **Owner check** on the phone. Then commit the rewrite alone.
6. **Docs.** When the screen was the last user of an old rule in `CLAUDE.md` or `docs/`, delete that rule in the same commit.

While working on a screen only its own scenarios run. The full regression suite runs only when the owner asks.

## The regression target

- **A new UI test target, `Regression Tests`, with its own scheme,** so it never runs as part of the app's tests or the release scenarios.
- **It reuses the scenario infrastructure the owner approved:** the app facade, one type per screen, every step named, scenarios that read as sentences, identifiers from the app's `TestIdentifier`. The facade and screen types move from `Scenario Tests/` into `UI Test Kit/` so both targets share them, and the regression target adds what it needs to them.
- **Coverage is its own.** It has a different purpose from `Scenario Tests`, so what those scenarios already cover doesn't count: every screen's regression scenarios are written in full.
- **Edge to edge means:** every control, every state (empty, one, many, too many), every error and offline path, every sheet and alert, going in and coming back, and the screen's own traps from `docs/SCREENS.md`.

## Traps: making the invisible visible to tests

The rule behind every trap: when a failure doesn't show on screen, the app reports it to the test through a channel that exists only in debug builds launched by these tests, and the test fails on it. Nothing ships.

### The probe (one mechanism for every counter)

A debug-only recorder in the app, switched on by a launch argument (`-RegressionProbe`). It counts events and publishes the totals as text on one invisible element at the app root. The test kit reads that element, decodes it, and asserts after each step. Every counter below is one more entry in the same probe; no new mechanism per trap.

| Counter | What it catches | Expected |
| --- | --- | --- |
| ViewModel created, per type | A `@State` ViewModel built again on a parent redraw, running its loads twice (the main `@Observable` risk) | Once per time the steps opened the screen |
| ViewModel alive, per type | A screen that never frees its ViewModel after closing: a retain cycle, often from a closure capturing `self` | 0 once the steps are back on Home |
| `Log.error` / `Log.fault` calls | Something failed silently while the screen still looked right | 0, unless the step causes the error on purpose |
| Requests per service | A refresh or download fired twice (AI Filtering refresh must join the running one) | The number the steps call for |
| Toasts requested, shown, dropped | The single-slot rules: priority drops, nudges waiting for idle Home, nothing during first run | As the step expects |
| Notifications and background tasks scheduled | The inactivity reminder and list refresh scheduled the right number of times | As the step expects |

### Accessibility audit

Every scenario ends with `performAccessibilityAudit()` on each screen it visited: missing labels, contrast, tap-target size, text that clips or doesn't scale. The first run on the old code will flag existing problems; each is fixed or listed by name as a known exception before that screen's rewrite starts.

**Moved to its own branch (owner, 2026-12-22):** the first full sweep's 124 findings are in `docs/future-plans/accessibility-audit.md`. The audit stays out of the scenarios until then.

### VoiceOver wording

`XCUIDevice.voiceOverService` (new) reports what VoiceOver says for an element (`Output.utterance`, e.g. "Add Favorites, button"). Key controls get their spoken text checked in English, including hints, which an element's label alone doesn't expose.

### Environment runs

The same scenarios re-run under conditions that break layouts, each one a launch argument or a device setting, so a screen's scenarios don't change:

| Run | How | Catches |
| --- | --- | --- |
| Largest accessibility text size | Launch argument for the content size | Clipped text and broken layouts, through the audit's text-clipped check |
| Hebrew and Arabic | `-AppleLanguages (he)` / `(ar)` | Mirroring bugs, like the picker swipe that went the wrong way (fixed 2026-12-18); swipe steps assert the selected option |
| Double-length pseudolanguage | Launch argument | Text that overflows in longer languages |
| Dark mode | `XCUIDevice.shared.appearance = .dark` | Surfaces and text that vanish in the dark; contrast through the audit |
| Landscape | `XCUIDevice.shared.orientation` | Compact-height layouts (Tip Jar's landscape layout) |
| iPad | The "Claude Tests iPad" simulator | The split view, sidebar selection, popovers |

### Hangs

A step that doesn't reach its next state within its timeout fails with the app's state attached. That turns Home's known endless layout loop (going back while the large title collapses) into a failure, not a stuck run. A hang is investigated from its spindump and recording the moment it happens.

### Out of reach, kept as they are

- **The Reporting Extension's screen** runs inside Messages; UI tests can't open it. Its unit tests stay.
- **iCloud sync** needs a signed-in device; simulators have no iCloud. Checked on the owner's iPhone as today.
- **The Message Filter Extension** has no screen; its unit tests cover it.

## What a rewrite changes

Every old convention in the screen, at once:

- `ObservableObject` / `@Published` → `@Observable`; `@StateObject` and `@ObservedObject` → `@State private var model` set in `init(model:)`, bindings through `$model` (see "One way to hold a ViewModel" below).
- `NavigationView` → `NavigationStack` (or `NavigationSplitView` where it's a sidebar).
- `DispatchQueue.main.asyncAfter` → `Task` with `Task.sleep`.
- Anything else the build marks deprecated.
- **No concurrency warnings left in the screen's files** under the strictest checking (`main-thread-data-access.md`: the warnings are the work, since Swift 5 mode reports them too).

## Step 0, before the first screen

Decided once, because several screens share them. Each is posted for approval with its placement:

1. **How a ViewModel is created exactly once** under `@State`: today `Screen.build()` and parents create them, and `init` starts work. This decides the new MVVM section of `CLAUDE.md`.
2. **`BaseViewModel`** under `@Observable`, and `@MainActor` as `main-thread-data-access.md` decides. That plan's manager and `AppManager` marking is done here, before the first screen, so every rewrite builds on main-thread-only managers.
3. **The probe:** its file and section, the launch argument, the invisible element. It is test support, not design system: no token, size or color.
4. **Shared components** used by several screens (row views, pickers, headers): rewritten with the first screen that uses them, and that screen's tests plus every other user's tests run.
5. **Move the scenario facade and screen types into `UI Test Kit/`** and create the `Regression Tests` target and scheme (the owner adds the target in Xcode).
6. **Prove each trap once** on one simple screen before writing any more scenarios: break the code on purpose (create a ViewModel twice, keep one alive, log an error, clip a label) and watch each test fail.

### Step 0 decisions (made 2026-12-18 overnight under the owner's option (a); for morning review)

1. **A ViewModel's `init` only stores its inputs; its work starts once, from the screen's first appearance.** Checked in Apple's docs: `StateObject(wrappedValue:)` takes an autoclosure and runs it once per view, but `State(initialValue:)` doesn't. A parent's redraw builds a new ViewModel through `Screen.build()` every time, and `@State` keeps the first one and throws the new one away. So an `init` that loads, fetches, subscribes or registers would run on every parent redraw. Only five ViewModels do work in `init` today: FilterTester (Combine subscriptions), Filters and StayReachable (Core Data fetches), TipJar (product load) and Home (launch flow, FlowManager registration, Spotlight). Their work moves to a `start()` that `BaseViewModel` runs once, through a `startIfNeeded()` called from the screen's `.onAppear`, which also fires again on the way back from a pushed screen. Home is the exception. It stays created once, inline in the `App` (`@State private var`, which Apple documents as lazy only when `private` and initialized inline), so its launch work could stay in `init`, but it moves to `start()` anyway for one rule everywhere. Rejected: parent-owned child ViewModels for every push. That rewrites the `Screen` router and FlowManager for all screens at once, which goes against screen by screen. Also rejected: `@State var model: ViewModel?` filled in `.task`, which Apple suggests, but it draws an empty first frame and breaks entrance animations.
   - **What the probe counts, as a result:** *started* per type (expected: once per opening) and *alive* per type (inits minus deinits, so the thrown-away copies cancel out; expected: 0 back on Home).
2. **`BaseViewModel` and `AppManager` are marked `@MainActor` first,** following the order in `main-thread-data-access.md`, before the first screen. `BaseViewModel` itself is not `@Observable`: it holds only `appManager`, which no view observes. Each subclass is `@Observable` on its own.
3. **The probe:** a `#if DEBUG` type, `RegressionProbe`, in `Framework Layer/RegressionProbe.swift` next to `SharedUITestsHelpers.swift` (where the other launch arguments live). It's switched on by `-RegressionProbe`, read through a new `ProcessInfo.isUsingRegressionProbe` beside `isUsingUITestData`. It publishes through one invisible 1×1 element identified by `TestIdentifier.regressionProbe` (`View Layer/Support/RegressionProbeView.swift`). The element lives in the toast overlay window, not the app root, because a sheet hides the content under it from UI tests, and the overlay window sits above sheets. Its value reads `key=count;…` sorted by key. It is test support, not design system: it adds no token or color, and its size is a private constant. **Built 2026-12-18:** `alive.<ViewModel>` (inits minus deinits, in `BaseViewModel`), `started.<ViewModel>` (in `startIfNeeded()`) and `loggedErrors` (every `Log.error`/`Log.fault`, through a debug-only observer in `Log`). The request, toast, notification and background-task counters are added with the first screen that needs them. Expect the accessibility audit and VoiceOver walks to meet this element: list it as a named exception, and it sorts last in VoiceOver order. Proven 2026-12-18 (step 6, below).

4. **Where the scenario facade goes (departure from item 5, done 2026-12-18):** it can't move into `UI Test Kit/`. That folder is also built into `Screenshots Automation`, which has its own `FilterTesterScreen`, `FilterListScreen`, `CommunityListsScreen` and `AIFilteringScreen`, so the move would clash. Instead, `Scenario Tests/Screens/` and `Scenario Tests/Support/` moved to a new top-level folder, `Scenario Kit/`, built into `Scenario Tests` and `Regression Tests`. `UI Test Kit/` and `SharedUITestsHelpers.swift` also gained `Regression Tests`. All three UI targets build. The `Regression Tests` target and scheme already exist (created 2026-12-18): iOS only, bundle id `com.grizz.apps.dev.Simply-Filter-SMS.Regression-Tests`, scheme copied from `Scenario Tests`.

### Step 6 results (2026-12-18, About's open-and-close scenario, iPhone and iPad)

- **The probe reads end to end** through the overlay window, over a sheet.
- **Leak: caught.** About's ViewModel kept in a static array left `alive.AboutView.ViewModel` at 1, and the step failed.
- **Silent error: caught.** A `Log.error` in About's ViewModel init failed the step, naming `AboutView.init`.
- **The probe's first run hung the app:** `record()` read its observed `counts` while a view body was creating a ViewModel, so that body started observing the probe, and each write redrew it and created the ViewModel again (99% CPU, proven with a sample). `counts` is now `@ObservationIgnored`. Rule: debug instrumentation called from a view body never reads observed state.
- **Errors are counted by where they were logged** (`loggedErrors.<Type>.<method>`), and the probe starts in the `App`'s `init`. The simulator always logs two launch errors (no background tasks, no iCloud); the scenarios allow those two by name. A total count with a baseline taken after launch would race the CloudKit error.
- **Created twice:** not provable on About. Its ViewModel does no work, so the rewrite gives it no `start()` (departure: the plan expected About to prove `started`). Proven on the first rewritten screen that has work in `init`, Tip Jar.
- **Accessibility audit: root cause found 2026-12-21.** Any visible window above the app's main one blinds the audit's Dynamic Type and text-clipped checks (labels and hit regions still work). Proven in a fresh template app: 3 findings with one window, 0 after adding a clear window at `.normal + 1`; a hidden window or one at `.normal` gives 3 again. Our toast window sat at `.normal + 1`; it's now `.normal` (still above sheets, About's copied toast checked by screenshot; About, Help, Tip Jar and Home toast scenarios pass on iPhone). With it, About alone reports 10 issues, real ones included: the app name's Dynamic Type is partial, "Made with ❤️…" is clipped, 4 contrast near-misses. Next: decide the known-exception list, then add the audit to the scenarios.

### What a screen's scenarios cover

Owner's rule (2026-12-19, replacing the earlier "only what the rewrite can break"): the scenarios test the screen's functionality, everything a person can do on it, with as few tests as possible. Each distinct mechanism gets one scenario; controls that work the same way share it (GitHub and X both open the in-app browser, so one is tapped). Every scenario also checks the ViewModel's life (`alive`, `started`) and that no error was logged. Static content and copy aren't tested.

### Screen analysis (2026-12-19)

For each screen: what it's for, what its scenarios check, and what is skipped. **Every skip is listed here with its reason; nothing is left out silently.** Each scenario also checks the ViewModel's life and that no error was logged. Status: ✅ tested, ⛔ skipped.

**About**: who made the app, how to reach the developer, how to support it.
- ✅ Open and close · copy the version (toast) · Developer Notes open and close · GitHub in the in-app browser · Tip Jar over About · Rate leaves the app and About is still there on return.
- ⛔ X: the same in-app browser as GitHub. ⛔ Email: on the simulator it copies the address, the same toast as the version; the Mail composer needs a Mail account, which the simulator doesn't have. ⛔ The App Store page itself: the test only proves the app hands off.

**Accent Color**: pick the app's tint.
- ✅ Open and close · a picked color is kept after reopening · Reset clears it.
- ⛔ Home's tint changing live: no element reports a color; the phone check sees it.

**Help**: get started, find answers, contact.
- ✅ Enable Filtering opens after Help closes · copy the support email (toast) · dismissed Siri tips stay hidden · FAQ opens from Help (FAQ's scenarios) · the Shortcuts link leaves the app and Help is still there on return.
- ⛔ Report Messages row: the same handoff as Enable Filtering. ⛔ GitHub: the same in-app browser as About's. ⛔ Swiping the Siri tips: a broken binding would still pass; the tips' loop is unit tested.

**FAQ**: answers, searchable.
- ✅ One answer open at a time · search opens every match · a Home search result lands on its answer.
- ⛔ Nothing else on the screen.

**What's New**: what changed, once per version.
- ✅ Continue closes it · Leave a Tip closes it and opens Tip Jar.
- ⛔ The close button: the same `markAsSeen` and dismiss as Continue. ⛔ Browse Community Lists: the same handoff as Leave a Tip. ⛔ Showing automatically once per version: FlowManager's, unit tested.

**Tip Jar**: support the developer with a tip.
- ✅ Tips load · choosing a tip updates the caption and price · buying a tip closes Tip Jar and shows the thank-you (with the fake store, below) · a Tip Jar link that opens the app shows first-run setup first, then Tip Jar (2026-12-21).
- ⛔ Not covered by UI tests, unit tests only (`TipJarViewModelTests`, unit-test scheme): cancelling leaves Tip Jar as it was; a failed purchase shows the error and clears it. Apple's store can't be made to cancel or fail from a UI test.
- ⛔ Apple's own sign-in and pay sheets: the fake store skips them. ⛔ "Tips unavailable": needs the store to fail at launch.

**Fake store (`-FakeStore`, debug builds only).** `TipJarManager.purchase` answers "bought" without the App Store; loading the tips is unchanged. Why not the real test store: Xcode applies a scheme's StoreKit file only on Run, never on Test, so a UI test's app gets Apple's sandbox (iPad: "Sign in to Apple Account") or whatever an earlier run left on that simulator (iPhone: a dialogs-off setting written by the unit tests' `SKTestSession`, which runs inside the app). The UI test's own `SKTestSession` writes to the test runner's settings, not the app's, and the app can't import StoreKitTest. Proven on both simulators, 2026-12-19. `TipJarViewModelTests` reset the StoreKit settings when they finish, so they no longer leave dialogs off on a simulator.

**Country List**: choose which countries' numbers are allowed.
- ✅ An allowed country stays allowed after reopening · search narrows the list.
- ⛔ Turning a country off: the same row and save as turning one on.

**Block Language**: pick a language to block.
- ✅ From Blocked Languages, the picked language joins the list · from the Add menu, it isn't offered again.
- ⛔ Nothing else on the screen.

**AI Filtering**: turn on the downloaded spam lists per language.
- ✅ A language stays on after leaving and reopening · one ViewModel per opening, none left behind · Improve AI Filtering opens over it and closes back · pull to refresh resets the footer's update time (it shows only to the minute, so the test waits for the next minute first: up to a minute per run) · a Home search result opens AI Filtering at its language (Scenario Tests' search scenario and a unit test, not repeated here).
- ✅ Offline with no lists, it says to go online (`-Offline`, debug builds only: the network monitor reports offline).
- ⛔ The menu's Improve AI Filtering: the same sheet as the row.

**Community Lists** (with Subscribe from URL): turn shared filter lists on and off, add your own from a link, remove them.
- ✅ A featured list turned on stays on after leaving and reopening · its details open and close · Subscribe from URL closes without adding anything · a link that isn't a filter list is refused until it's fixed · Subscribe adds the list turned on · removing it with Edit ends editing and brings back the empty state · Create a List opens in the in-app browser · pull to refresh resets the footer's update time (up to a minute per run) · a Home search result opens the list expanded (Scenario Tests' search scenario, run again after the rewrite, not repeated here).
- ⛔ Turning a list off: the same toggle and save as turning it on. ⛔ Swipe to delete: the same delete as Edit (Scenario Tests swipes). ⛔ Submit a List, the footer links and a list's homepage: the same in-app browser as Create a List. ⛔ A failed subscribe ("couldn't subscribe"): the download can't be made to fail from a UI test; `-Offline` only changes what the network monitor reports. ⛔ The Stay Reachable offer after turning a list on: FlowManager policy, unit tested. ⛔ Featured lists can't be removed: no delete is offered, nothing to tap.

**Filter Tester** (Test Your Filters): type a sender and a message and see what would happen to it.
- ✅ Each message's verdict shows as it's typed · clearing both fields removes it · a different message gets its own verdict · with no sender, only the message is tested · open and close, nothing left behind. Every verdict the engine can give is exercised by Scenario Tests through this screen.
- ⛔ The VoiceOver announcement of a new verdict: UI tests can't hear announcements. ⛔ Promotion and transaction verdicts here: the same result row as junk. ⛔ Found and parked: with an allow filter that matches phone numbers, the no-sender test always says Allowed (see *Waiting for the owner*); the test uses the Links rule so it passes on today's code.

**Report Message**: send a message to the developer as junk or not junk.
- ✅ Report is off until something is typed · picking Not Junk · Report shows the thank-you and closes the sheet by itself · close without reporting, nothing left behind. Runs with `.offline`: the app skips the upload when offline, so the test never writes to the real reports table.
- ⛔ That the report actually reaches the backend: only by sending a real report, which the tests must never do (it lands in the reports the owner reviews). ⛔ The VoiceOver announcement: can't be heard by UI tests.

**Filter Transfer Preview** (Export and Import Filters): choose which filters go into a file or come in from one.
- ✅ Export shows each list's count · leaving out a whole list updates its count · close · Export opens the share sheet, and closing the share sheet closes Export too · Import brings in only what's left selected (checked with Test Your Filters).
- ⛔ Picking single filters: the same selection as Select None, row by row. ⛔ The "will clear" warning and the duplicate and invalid counts: need a crafted file in Files; the counting is unit tested. ⛔ Saving to Files: the system's own picker (Scenario Tests saves through it).

**Stay Reachable**: allow your name and street so deliveries get through.
- ✅ Opens from its toast and from the Add Filter menu · a text that's already allowed is skipped, with a note · Add counts only what's new · reopened, it shows what it added · clearing a field and saving removes its filter · close, nothing left behind · a phone-language section is removed from its header menu, added back from Add Language, filled and saved, and reopened it still shows the name (2026-12-21; the menu opens since the Add Language tap fix in `548d452`).
- ⛔ Changing a section's language from its header menu: the same picker as removing, not repeated. ⛔ "Entered twice" in another language, and each language's own labels: Scenario Tests check both with Hebrew. ⛔ The toast showing at most twice: FlowManager policy, unit tested.

**Filter Editor** (Add Filter and Edit Filter): one allow or block filter and its options.
- ✅ Add saves a filter with its folder and letter case (checked with Test Your Filters) · More is remembered for the next Add · a duplicate can't be added · close without adding · edit changes the text, folder and target · a pattern's test field says Match · editing a pattern offers no matching choice.
- ⛔ "Invalid pattern": the same warning-and-disabled path as Duplicate. ⛔ The Siri tip: the same dismiss-and-remember as Help's tips. ⛔ Swipe-to-select on the option pickers: a gesture on top of the same buttons.

**Filters** (Allow List, Block List, Blocked Languages): the filters of one kind.
- ✅ A filter's text changed in its row is saved (the list reads it back when reopened) · swipe deletes one · Edit selects several and deletes them · the empty state comes back (Home's count follows) · a blocked language moves to another folder (its row says so when reopened) · deleting a blocked language removes it · adding from the list and opening the editor from a row (Filter Editor's scenarios).
- ⛔ The menu's Add: the same Add Filter sheet as the Add row. ⛔ A search result landing on its row: Scenario Tests' search scenario, run again after the rewrite. ⛔ The new-filter dot: a list row's animation, which UI tests can't see.

**Enable Extension** (first-run setup, Enable Filtering, Improve AI Filtering): the steps to turn the extension on.
- ✅ Open Settings leaves the app and the sheet is closed on return · it frees its screen. First-run setup is opened and closed by every test's launch; Improve AI Filtering opens and closes in AI Filtering's scenarios; Enable Filtering's close in Help's.
- ⛔ The looping step animation: motion only. ⛔ Toasts waiting while first run is up: FlowManager policy, unit tested.

**Home**: the app's main screen, with search and the iPad sidebar.
- ✅ Block All Unknown Senders locks the other filters until it's off · a filter stays on after leaving Home · the short sender length menu, checked with Test Your Filters · a filter added from the Add Filter menu updates its list's count · importing a file with nothing new says so · a search result opens its filter and search reopens with the last query. The menus' other items are each covered by their own screen's scenarios; the iPad sidebar is used by every scenario's iPad run.
- ⛔ Deep links: not added yet; item 2 turned out not to be a bug, so a scenario can come back. ⛔ The inactivity reminder ask and the review prompt: FlowManager policy, unit tested. ⛔ Spotlight results: the system's search, out of the app. ⛔ Random emoji on tapping the emoji rule's icon: no behavior to check.

### AboutView coverage (2026-12-18)

1. **Open and close:** `alive.AboutView.ViewModel` is 1 while open and 0 back on Home; no errors logged.
2. **Copy the version:** the copied toast shows over the sheet (requested 1, shown 1, dropped 0). Proven by requesting it twice, which the test caught.
3. **GitHub:** opens in the in-app browser over the sheet; closing it returns to About. Covers X, the same mechanism.
4. **Tip Jar:** opens as a sheet over About and closes back to it; `alive.TipJarView.ViewModel` goes back to 0. About builds its ViewModel inside the sheet's content, the pattern the rewrite replaces.

Skips are in the screen analysis above.

Test traps found: the toast overlay always holds a hidden placeholder toast, so a toast check waits for the expected text on screen. UI tests see elements hidden from VoiceOver, so "hidden from VoiceOver" can't be tested. A list only builds rows on screen, so a missing element may just be off screen. Safari's Close is looked up inside the browser view and tapped after `IsPageLoaded=true`; with an app-wide lookup the tap opened the page menu (cause unproven).

### ChooseAccentColorView coverage (2026-12-18)

1. **Open and close:** `alive.ChooseAccentColorView.ViewModel` is 1 while open and 0 back on Home; no errors logged.
2. **A picked color is kept:** picking turns Reset on; after closing and reopening, Reset is still on, so the ViewModel read the saved color; Reset turns it off. Proven by making the ViewModel ignore the saved color, which the test caught.

Traps found: the system color picker runs out of process, so its controls read as disabled and the pick is a coordinate tap on the grid. Picking re-tints Home, which redraws and builds a second ViewModel in the sheet content (`alive` reads 2 while open after a pick), so the leak check is after closing. Home's live tint isn't tested; the phone check sees it.

### FAQView coverage (2026-12-18)

1. **One answer open at a time:** opening a second question closes the first; closing returns to Home with `alive` 0 for FAQ's and Help's ViewModels. Proven by letting several answers stay open, which the test caught.
2. **Searching opens every matching answer** ("report" opens two).
3. **A Home search result lands on its answer** (the reveal path: Help's ViewModel hands FAQ's the question, FAQ scrolls to it).

Traps found: on iPhone the FAQ search sits at the bottom and, while active, hides the toolbar's close button; the step taps the search's own "close" first, as a person would. iPad has no such button; the toolbar's close stays. Home's search field stays in the tree under the sheet (not hittable), so FAQ's field is picked by hittability.

**Fixed 2026-12-21 (iPad only):** closing Help while FAQ's search was active left FAQ's and Help's ViewModels alive, with FAQ's whole view graph (the debugger showed FAQ's `@State` storage held by its own views and bindings, no single outside holder). FAQ's close button now ends the search first (`.searchable(isPresented:)` set to false), then closes Help: 0 and 0, against 1 and 1 on every run without it. Scenario: *Closing FAQ during a search leaves nothing behind*.

### HelpView coverage (2026-12-18)

1. **Enable Filtering opens after Help closes** (the Get Started rows hand Home the next screen); Help's and FAQ's ViewModels reach 0 once Help is gone.
2. **Copying the support email shows the copied toast over Help** (requested 1, shown 1, dropped 0). Shares its wait with About's through `expectCopiedToast(over:named:)` in Scenario Kit.
3. **Dismissed Siri tips stay hidden after reopening Help.** Proven by binding every tip's dismiss to a constant, which the test caught.

Cut: swiping the Siri tips. The test only showed that the system scroll view scrolls; a broken scroll-position binding would still pass it. The Reporting row uses the same handoff as Enable Filtering, GitHub the same in-app browser as About.

**Departure from Step 0 decision 1:** Help's ViewModel takes the search focus in `init` and opens FAQ directly (`path = [.faq]`); the decision's list of five missed it. It stays in `init`: copies built on a parent redraw find the focus already taken, and moving it to the first appearance would push FAQ visibly instead of opening on it.

### WhatsNewView coverage (2026-12-18)

1. **Opens from the menu and Continue closes it;** `alive.WhatsNewView.ViewModel` 1, then 0.
2. **Leave a Tip closes What's New and opens Tip Jar** (the actionable-entry handoff through Home); Tip Jar's ViewModel 1, then 0. Proven by dropping the handoff call, which the test caught. Browse Community Lists uses the same handoff.

Not covered: the automatic showing once per version, which is FlowManager's and has unit tests.

Trap found: What's New's notes build every row, so "Leave a Tip" exists and reads as hittable while it sits behind the Continue bar; a tap there hit Continue and closed the sheet with no handoff (failed once on iPad, by where the scroll happened to stop). The step scrolls until the row is fully above the bar.

### TipJarView coverage (2026-12-18)

1. **Opens from the menu, loads its tips and closes;** `alive.TipJarView.ViewModel` 1, then 0. The tips come from the scheme's local StoreKit configuration (`TipJar.storekit`), not the network.
2. **Choosing a tip updates its caption and the Tip button's price** (the picker's binding). Proven by pinning the selection to a constant, which the test caught.

Not covered: buying a tip (the system purchase sheet runs out of process) and the unavailable state (needs StoreKit to fail).

**Rewrite:** the product load moved from `init` to `start()`, run once from the first appearance. The first scenario then also expects `started.TipJarView.ViewModel` to be 1 (added with the rewrite; the old code has no `start()`). Proven by removing the run-once guard and starting twice on appear: the probe read 2 and the test failed. This closes Step 6's open "created twice" item.

### CountryListView coverage (2026-12-18)

1. **An allowed country stays allowed after reopening** (the row's selection, saving through the manager, reading it back when the list opens); `alive` 0 after each close. Proven by ignoring the saved countries on open, which the test caught. Uses Israel, which the list always shows first; a country deep in the 18-page list is past the swipe helper's reach.
2. **Searching narrows the list** ("Germ" shows Germany, not France): the search binding.

Shared with FAQ: the sheet's search field is the hittable one (`sheetSearchField`), and ending a search before closing (`endSheetSearch(revealing:)`) is one helper in Scenario Kit.

### BlockLanguageView coverage (2026-12-18)

Both ways in, one scenario each: from Blocked Languages (the parent-owned `.sheet(item:)` and its `onAdded` handoff; the picked language joins the list) and from Home's Add menu (the `Screen` route; the picked language is no longer offered when the picker opens again). `alive` 0 after each close. Proven by closing without saving, which both caught. Not covered: the Stay Reachable offer after adding, which is FlowManager policy with its own unit tests.

### FilterEditorView coverage (2026-12-19)

**Found on the old code: every filter saved through Add Filter leaves its editor's ViewModel alive.** Measured on iPhone with the probe, adding three filters from the Block List: `alive.FilterEditorView.ViewModel` 1, 2, 3. Opening and closing Add Filter without saving leaves 0. Not pinned to a line yet. As with AI Filtering, the old-code scenarios can't assert it, so the check that the count doesn't grow comes with the rewrite, which has to fix it.

**After the rewrite (2026-12-19 overnight): still there, parked.** The rewrite alone didn't fix it: three adds still leave three editors alive. `heap` on the simulator app shows each kept editor inside SwiftUI's own `@State` storage (`StoredLocation<FilterEditorView.ViewModel>`), next to the bindings of its four `GlassPicker`s (folder, target, matching, case). Ruled out one at a time: the Siri tip (hidden: still 3), the Stay Reachable offer after saving (skipped: still 3), the pickers' drag gesture (removed: still 3). The app can't be traced address by address (the simulator process isn't debuggable to `leaks --traceTree`). Next suspect: `GlassPicker`'s `.accessibilityRepresentation` segmented `Picker`, which UI tests drive and the accessibility runtime may keep; if so it's a VoiceOver/UI-test-only hold. Checking that needs the owner's Xcode memory graph on a real run. Meanwhile Filter Editor has no doesn't-grow check, against the plan.

### Rewrite of screens 10–18 (2026-12-19 overnight)

All nine on `@Observable`, `@State private var model` set in `init(model:)`, `NavigationStack`, `Task.sleep` for every delay. Row and results components (`CommunityListRowView`, `FilterRowView`, `SearchResultsView`) take their parent's cached ViewModel as `let model`. Departures:

- **Home's launch work moved from `init` to `start()`,** run once from Home's `.onAppear` and from `appBecameActive()`, whichever comes first. The `App` holds Home's ViewModel as `@State`. Home's unit tests call `startIfNeeded()` after creating it.
- **Home's rule toggles:** the setter holds Home weakly and the toggle writes through `setRule(at:isOn:)`, a copy-then-write like AI Filtering's `setLanguage(at:isOn:)`. Writing `rules[index].state` in place crashed two unit tests once the setter replaced `rules` mid-write (simultaneous access); the tests now call `setRule`.
- **Filters refreshes on `.filtersStateChanged`** (owner item 3), started in `start()`. Its first-frame fetch stays in `init`, as AI Filtering's and Help's do: the empty state is chosen from it on the first frame.
- **Filters:** a dismissed sheet refreshes through `.sheet(item:onDismiss:)` instead of watching the published ViewModel. Community Lists did too until 2026-12-22: `onDismiss` runs only once the sheet is gone, so the first list replaced the empty state all at once in plain sight. It now refreshes when the sheet starts to close, as in 4.0.6.
- **Filter Tester:** the Combine debounce became a cancellable `Task` started from `text`/`sender` `didSet`.
- **Not converted: the toast overlay** (`OverlayWindowModifier.ViewModel`, `ToastView.ViewModel`). It isn't a screen: it lives in its own UIKit window and does its setup in `init` because Home creates it before any view appears. Left `ObservableObject` for a separate toast pass.
- **Filter Editor's leak is fixed** (owner item 4, 2026-12-21).
- **Not converted then, converted 2026-12-22: Home's search** (`HomeSearchModifier.ViewModel`, `SearchResultsView.ViewModel`). Converted to `@Observable`, opening a search result crashed the app inside SwiftUI's search field (`UISearchTextField.textOnlySelectedRange.setter` → `String.UTF16View._offsetRange`: a selection applied to text it doesn't fit). Keeping the next-turn `DispatchQueue.main.async` hops didn't help. Reverted to the committed code; Home's search scenario passes again. Owner item 5.

### FilterListLanguagesView coverage (2026-12-18)

1. **A language turned on stays on after leaving and reopening** (the `StatefulItem` toggle binding saving through the manager). Proven by dropping the setter, which the test caught. Uses the test catalog. On iPad, leaving means opening Block List, because the split layout keeps the detail on screen.
2. **Improve AI Filtering opens over AI Filtering and closes back to it** (`sheetScreen`); Enable Extension's `alive` goes 1 → 0.

**Found on the old code: every AI Filtering ViewModel leaks.** Measured with the probe on iPhone: 2 alive after the first opening, 3 after leaving, 5 after reopening, 6 after leaving again. Two causes:
- `StatefulItem` keeps its setter strongly, and `makeLanguages()` passes `self.setFilterListActive`, so each ViewModel holds itself. Proven: with only that setter made weak, the count stops growing (2, 3, 2, 3).
- Home's detail column calls `screen.build()` on every Home redraw, and the view holds its model as `@ObservedObject`, so each redraw builds a new ViewModel and swaps it in.

The old-code scenarios can't assert one ViewModel, so the `alive` checks for AI Filtering come with the rewrite (`@State` keeps the first ViewModel; the setter goes weak). Home's `rules` use the same strong setter; Home's ViewModel lives as long as the app, so it does no harm there, but it is fixed with Home's rewrite.

**FilterListLanguagesView rewrite (2026-12-18).** Besides `@State`, `@Observable`, `start()` for the observers (tokens kept and removed in `deinit`, as `SchedulingManager` does) and Task-based delays, the toggles needed three fixes, each proven on iPhone:
- **The setter is weak.** Fixes the leak above; the third scenario (`started` once per opening, and the `alive` count after leaving doesn't grow) caught the strong setter put back (3, then 6).
- **`StatefulItem`'s `==` compares `state` too.** `@Observable` doesn't notify when a new value equals the old one, and `==` compared only the item, so turning a language on didn't redraw the screen. Nothing else compares `StatefulItem` values.
- **A toggle goes through `setLanguage(at:isOn:)`, which changes a copy and writes it back.** Writing `languages[index].state` in place keeps exclusive access to `languages` open while `StatefulItem`'s `didSet` saves, and the save updates SwiftUI, which reads `languages`. With a plain binding the row's accessibility value stayed "off" while the switch showed on (a VoiceOver bug, and a flaky test); with a closure binding writing in place, the app crashed on an exclusivity violation. **Home's rewrite must do the same for `rules`.**

**One way to hold a ViewModel (owner's decision, 2026-12-18).** Every screen holds its ViewModel as `@State private var model`, set in `init(model:)`, including screens whose parent creates it (FAQ, What's New). `ViewWithPersistentStoreReload` is gone: a screen calls `.persistentStoreReload(self.model)`, so `model` can be `private`. The rule is in `CLAUDE.md`'s MVVM section.

**Stored properties (owner's decision, 2026-12-19).** A property set only in `init` is a `let`, which `@Observable` doesn't track, so it needs no `@ObservationIgnored`; the mark is only for a `var` the screen never draws (observer tokens). Deferred until every screen is rewritten and has its tests: make `DefaultsManagerProtocol` class-only (`AnyObject`) so the ViewModels holding it can use `let`. Today it isn't, so assigning `accentColorRGB` through a `let` doesn't compile.

**`NavigationStack` and entrance motion (2026-12-18).** Inside `NavigationStack`, a sheet's `.onAppear` runs before its content has its final width. `entrance` and `writeOn` used `.animation(_:value:)`, which animated that first layout too: on What's New and Tip Jar the sheet slid up empty, then the text reflowed from a narrow column and the signature flew in. Both now use the scoped `.animation(_:body:)`, so they animate only their own effects. The owner checked the fix on the phone. Any other appear-driven `.animation(_:value:)` on a screen moved to `NavigationStack` gets the same check.

## Swift 6 mode

Last, after Home, as its own step: switch the app target, then the extensions, then the tests, to Swift 6 mode. Most of its value comes earlier, from the main-thread marking and the warning-free screens; the switch itself mainly turns the remaining warnings into errors. `main-thread-data-access.md` lists what neither mode catches (a fetched object read on another thread, a Combine `sink` without `receive(on:)`); those stay covered by `ConcurrencyDebug` and review.

**Done 2026-12-19 overnight, uncommitted with the rewrite.** All seven targets are on `SWIFT_VERSION` 6.0 and build with no warnings (forced full recompile: 284 files in the app, extensions and unit tests; 61, 50 and 29 in the three UI test targets). 696 unit tests pass. What it took:

- **Services on the main actor:** `HTTPServiceBase` and the service protocols are `@MainActor` (every caller already was); the stateless `HTTPService` is `final` and `Sendable`. `FilterListService.fetch` takes its request as `sending`, since each request is built right before it's sent. Making the request types `Sendable` instead would cascade into `[String: Any]` bodies.
- **`UserNotificationCenterService` is `@unchecked Sendable`:** it holds only `UNUserNotificationCenter`, which Apple documents as safe from any thread but the SDK doesn't mark. `schedule` takes a `sending` request; the reminder comes from a `nonisolated static func`, and the 30-second test reminder is built inside the task that sends it.
- **`TipJarManager` is `@MainActor`** (it was the odd one out; CLAUDE.md updated). Its transaction-updates task is a `let`, so `deinit` can cancel it.
- **`MessageEvaluationManager` is `final` and `@unchecked Sendable`:** the extension calls it off the main thread and `performAndWait` guards its context. `@unchecked Sendable` is what lets the app's path keep the plain `MainActor.assumeIsolated { persistenceManager.context }`; the `nonisolated(unsafe)` local it once used was dropped 2026-12-21.
- **Observer tokens removed in `deinit`** (Scheduling, AI Filtering, Community Lists, Filters, one unit test) use `isolated deinit` since 2026-12-21. An iOS 17 target compiles it with a fallback, checked by building a sample. Every Swift 6 mark was re-checked by removing it and building: the shield timer's `nonisolated(unsafe)`, the notification service's `sending` and one probe `nonisolated` were dropped; the rest fail or warn without them.
- **Small isolation fixes:** `NLLanguage.allSupportedCases` became a `let`; `ToastView.ViewModel`, `ShieldGlintIcon`'s clock, `PersistentStoreReloadRefreshing`, `withMotionAnimation`, `AnyTransition.motion`, `ReducedMotion.isEnabled`, `HorizontalDrag.isHorizontal`, the toast `timeout` and `HomeSearchMotion` are `@MainActor`; Filter Editor's `==`/`hash` are `nonisolated` (they read only the `let id`); What's New reads `titleCapHeight` into a local before its alignment closure.
- **Report Message** dropped its `async let` pair: it sends the report, then sleeps whatever is left of the minimum loading time (same timing, no child task carrying the app manager).
- **Tests:** `HTTPServiceTests` is now `@Suite(.serialized)`: its six tests shared the stub's static state while running in parallel, a latent race. Two mocks are `@unchecked Sendable`; Community Lists' announcement test records into a property, like its sibling in `FilterListManagerTests`.

## Order

Leaf screens first, Home last:

1. AboutView
2. ChooseAccentColorView
3. FAQView
4. HelpView
5. WhatsNewView
6. TipJarView
7. CountryListView
8. BlockLanguageView
9. FilterListLanguagesView (AI Filtering)
10. CommunityListsView, with AddCommunityListView
11. FilterTesterView
12. ReportMessageView
13. FilterTransferPreviewView
14. StayReachableView
15. FilterEditorView
16. FiltersView
17. EnableExtensionView
18. AppHomeView, with search and the iPad sidebar

## Checked 2026-12-18 (Apple's docs, iOS 27 SDK)

- **VoiceOver:** `XCUIDevice.shared.voiceOverService` has `enable()`/`disable()`, `currentSpeech()`, and `moveForward()`/`moveBackward()`/`moveIn()`/`moveOut()`, each returning an `Output` whose `utterance` is the spoken text. It can't jump to an element. A check walks with `moveForward()` from the screen's first element until the expected utterance comes up, with a step limit so it can't run forever.
- **Accessibility audit:** `performAccessibilityAudit(for:_:)` exists only on `XCUIApplication`, so it always audits the whole visible app. The issue handler decides per issue, which is how a known exception gets listed by name (by its `element`'s identifier or label and its `auditType`).
- **Content size and the double-length pseudolanguage:** no documented launch argument. The usual UIKit defaults are `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` and `-NSDoubleLocalizedStrings YES`. Unverified on iOS 27: each is proven with one run (step 6) before any scenario relies on it.
