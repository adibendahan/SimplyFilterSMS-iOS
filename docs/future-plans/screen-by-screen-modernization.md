# Screen-by-screen modernization, behind regression tests

Goal: every screen on Apple's current APIs and conventions, with no change in behavior. Each screen first gets regression tests that cover it edge to edge, passing on the old code; then it is rewritten in one pass; then the same tests must pass again. Not started; nothing here is approved beyond writing the plan.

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

- `ObservableObject` / `@Published` → `@Observable`; `@StateObject` → `@State`, `@ObservedObject` → a plain property, bindings through `@Bindable`.
- `NavigationView` → `NavigationStack` (or `NavigationSplitView` where it's a sidebar).
- `String(format:)` on text people see → localized interpolation or format styles, so Arabic gets its own digits.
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

## Swift 6 mode

Last, after Home, as its own step: switch the app target, then the extensions, then the tests, to Swift 6 mode. Most of its value comes earlier, from the main-thread marking and the warning-free screens; the switch itself mainly turns the remaining warnings into errors. `main-thread-data-access.md` lists what neither mode catches (a fetched object read on another thread, a Combine `sink` without `receive(on:)`); those stay covered by `ConcurrencyDebug` and review.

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

## Still to check before Step 0

- The exact launch arguments for content size and the double-length pseudolanguage on iOS 27; Apple documents pseudolanguages only through the scheme editor.
- `XCUIVoiceOverService`: how to move focus to an element and read its output.
- Whether `performAccessibilityAudit` can be limited to one element's subtree, or only to the whole app.
