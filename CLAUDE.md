# CLAUDE.md

Guidance for Claude Code in this repository. Only what the code doesn't say; for the rest, read the code.

> [!CAUTION]
> **THE DESIGN SYSTEM IS CLOSED. NEVER ADD ANYTHING TO IT WITHOUT ASKING FIRST.**
> That means no token, name, text style, color, size, spacing, opacity, radius, `Scaled` entry, shared component or shared modifier (`AppDesign` and everything in `View Layer/Design/`), and no entry on the design page. To add one, first send a message that starts with **ADDING TO THE DESIGN SYSTEM:**, naming the exact addition and why the existing names can't do the job, then wait for an explicit yes. Aim to fit an existing name first; a value only one screen truly needs is a last resort, and stays on that screen as a named constant. No exceptions, no "small" additions, no adding now and mentioning it later. Breaking this rule ends the work. Full rule: [docs/rules/PROCESS.md](docs/rules/PROCESS.md).

## Project

Simply Filter SMS (Swift/SwiftUI, iOS 17+) filters SMS from unknown senders with Apple's IdentityLookup. Targets: the app, a Message Filter Extension (allow / junk / transaction / promotion), a Reporting Extension (report from iOS Messages), `Tests`, `Screenshots Automation`, and `Scenario Tests`. Data syncs through Core Data + CloudKit, shared with the extension through the App Group `group.com.grizz.apps.dev.simply-filter-sms`. No package managers.

- **Build and test through Xcode.** New files join their folder's targets on their own; what the MCP can't change, such as target membership, is edited in the JSON project file (see the Xcode rules). Running tests: [docs/TESTS.md](docs/TESTS.md).
- **`Screenshots Automation` is the App Store screenshot generator,** run only through `Extras/screenshots.sh` (`--help`). Don't run it as testing. It, `Scenario Tests` and `Regression Tests` share `UI Test Kit/`. The screen types shared by the two test targets live in `Scenario Kit/`, outside the screenshot target, which has its own screens with the same names.
- **Zero flaky or broken tests.** Every unit test passes on every run. A test that fails intermittently or for an environmental reason is fixed or deleted the day it's found, never documented as "known" or left disabled.
- **Localization:** all app text is in one String Catalog, `Resources/Localizable.xcstrings` (app and Reporting Extension). The build extracts every `"key"~` literal into it and marks keys the code no longer uses as stale. Keys looked up by a name built at runtime (`callingCode_`, `spotlight_`, Stay Reachable's labels) or only in `#if DEBUG` code are invisible to it and stay manual. Edit the catalog only through the Xcode MCP's String Catalog tools, never by editing the file.

**Docs** (only what the code doesn't say):
- [docs/FRAMEWORK.md](docs/FRAMEWORK.md) — evaluation order, refresh and sync rules, `.sfsfilters` compatibility, scheduling
- [docs/SCREENS.md](docs/SCREENS.md) — one sentence per screen, plus its traps
- [docs/EXTENSION.md](docs/EXTENSION.md) — Message Filter and Reporting extension constraints
- [docs/TESTS.md](docs/TESTS.md) — running tests, mock conventions, the screenshot target
- [docs/AUTOMATIONS.md](docs/AUTOMATIONS.md) — how to run each script and fastlane lane
- [docs/LOGGING.md](docs/LOGGING.md) — the log line convention and the keep/drop checklist; every new code path follows it
- [docs/DESIGN.md](docs/DESIGN.md) — design principles and the accent-color rules
- [docs/AWS_SETUP.md](docs/AWS_SETUP.md) — the reporting backend and S3 hosting of the AI Filtering lists
- [docs/localization/](docs/localization/) — per-language translation guides used by `/add-language`
- [docs/workflows/](docs/workflows/) — the steps behind each `/` command; `.claude/` only points here

**Rules — imported into every session and binding on all work.** Other agents that don't resolve `@` imports must read these files before starting any work session:

@docs/rules/CODE_STYLE.md
@docs/rules/PROCESS.md
@docs/rules/GIT.md
@docs/rules/XCODE_AND_TESTS.md
@docs/rules/DATA_SAFETY.md
@docs/rules/COMMUNICATION.md

## Architecture

- **Layers:** `Framework Layer/` (managers), `Services Layer/` (thin network gateways), `View Layer/` (screens and components). `AppManager.shared` creates and holds every manager and service; `AppManager(inMemory: true)` for tests and `AppManager.previews` for previews. Every manager has a `*Protocol` in `Managers/Protocols/`.
- **Managers own policy; services are gateways.** `FilterListService`, `ReportMessageService` and `UserNotificationCenterService` only fetch, post or schedule; what to do with the result is decided in a manager.
- **Every request is a type** in `Services Layer/Requests/` that owns its full `url` and `headers`; services never pass a base URL.
- **`Shared with Extension/`** is compiled into the app and the Message Filter Extension. Also compiled into the extension from elsewhere: `FilterTransferManagerProtocol.swift` (the `.sfsfilters` types and their only validation path), `MessageEvaluationManager(Protocol).swift` and `FilterListCatalogResponse.swift`.
- **`MessageEvaluationManager` has two initializers:** the app's `init(persistenceManager:)` follows the live context across `reloadContainer()`; the extension's and tests' `init(inMemory:)` owns a store loaded synchronously.
- **AI Filtering refresh** runs on the main actor; a concurrent caller joins the running refresh (`refreshTask`).
- **CloudKit recovery:** `reloadContainer()` runs only on a genuine offline→online reconnection (`NetworkStatus.isReconnection(from:)`). `.unknown` is not a network state: rebuilding the stack on the monitor's first report aborted the initial import. A failed setup is left to Core Data's own recovery; never retry it with `reloadContainer()`. After a reload, screens holding Core Data objects refresh through `.persistentStoreReload(self.model)`.
- **Database types are `@MainActor`:** `AppManager`, `BaseViewModel` and every manager and service but `DefaultsManager` and `MessageEvaluationManager` (the extension calls it off the main thread; `performAndWait` protects it, so it is `@unchecked Sendable`). An observer token is removed in an `isolated deinit` (it works on iOS 17: older systems get a compiler fallback), never through a `nonisolated(unsafe)` token. Apple's typed `NotificationCenter` messages need iOS 26. Fetched objects never leave the main thread. A Combine `sink` that touches them needs `receive(on: DispatchQueue.main)`, which the compiler doesn't check. An `addObserver(… queue: .main)` body goes in `MainActor.assumeIsolated`; never use `assumeIsolated` to quiet a warning on any other queue.
- **Inactivity reminder clock:** only the `scenePhase` `.active` hook (`AppHomeView.ViewModel.appBecameActive()`) moves it. Nothing on the launch path may, because `didFinishLaunching` also runs for background wakes. `AppDelegate` lifecycle methods like `applicationDidBecomeActive` never run in this scene-based app.
- **FlowManager decides what claims the user's attention next and never presents anything itself.** Screen order: first run → launch (file / deep link) → automatic What's New → user `requestScreen`. `nextScreen()` occupies it until `completeScreen`.
- **FlowManager also holds the app's one toast slot.** A toast is dropped when the shown or pending one has a lower `priority` (0 is most urgent); there is no queue. Toasts show over sheets, except nudges (`isNudge`), which wait until Home is idle. During first run no toast shows: each waits until the Enable Extension screen closes, or, when it closed by opening Settings, until the app is active again.
- **One window only:** the `App` holds a single Home ViewModel, so `UIApplicationSupportsMultipleScenes` is false and scene-manifest generation is off (generation overrides the plist). Don't re-enable without a Home per window.

## MVVM

- **ViewModel:** `@Observable class ViewModel: BaseViewModel` inside `extension SomeView { }`, used as `SomeView.ViewModel`. `BaseViewModel` holds `appManager`. Views never touch managers. A property set only in `init` is a `let`; `@ObservationIgnored` marks a `var` the screen never draws.
- **One way to hold a ViewModel:** every screen holds it as `@State private var model: ViewModel`, set in `init(model:) { _model = State(initialValue: model) }`, whoever creates it. Bindings come from `$model`, never `@Bindable`; a screen refreshing after a store reload passes it in, `.persistentStoreReload(self.model)`.
- **Navigation:** `Screen.build()` makes each View + ViewModel. ViewModels publish `navigationScreen` (push) and `sheetScreen` (sheet); Home's sheets go through `FlowManager`.
- **Closures SwiftUI or UIKit keep after the screen closes capture the ViewModel weakly** (`[weak model = self.model]`): toolbar `Menu` buttons (UIKit keeps a menu's actions), a binding passed to `.environment` (stored in UIKit's traits: use `$model.weak(…)`), Filters' editor sheet's `item:` binding (SwiftUI's sheet presenter keeps it after the sheet closes: `$model.weak(…)`), Country List's `.searchable` text binding (kept after its sheet closes on iPad: `$model.weak(…)`), and a `List`'s row bindings, row buttons, `.onDelete` and `.refreshable`. Capturing `self` there keeps the screen's ViewModel alive after it closes. A row builder called inside `ForEach` is `static` and gets the values it needs, not `self`. The scenarios' `app.finish()` catches a miss.
- **Sheet callbacks — don't touch `Screen`.** Associated values break its `Int` raw values and the whole router. The presenting ViewModel owns the presented one (`var fooViewModel: FooView.ViewModel?`, `Identifiable` via `let id = UUID()`), injects the closure when creating it, and presents with `.sheet(item:)`. Example: `FiltersView.ViewModel.addFilterViewModel`.
- **Home alerts aren't `Screen`s:** a `var showFooAlert: Bool` plus `.alert(isPresented:)`. Never add a `Screen` that builds `EmptyView` to route one. To wait behind first run / launch / What's New, raise it from `navigationScreen`'s `didSet` (`oldValue != nil && navigationScreen == nil`) and guard on `isHomeIdle`. Nudges sharing that hook are mutually exclusive: `tryRequestReview()` returns whether it prompted, and the inactivity ask runs only when it didn't.
- **Toasts go through `flowManager.requestToast`,** never a screen's own `ToastView`: Home's `OverlayWindowModifier` shows them in an overlay window. Each `ToastView.Toast` has a `timeout` and hides itself; no timers at call sites.
- **Web links open in the in-app browser** (`.inAppBrowser()`, applied by `Screen.build()` and the app root); App Store links go to the system. A sheet presented outside `Screen` (e.g. `AddCommunityListView`) applies it itself, or its links try to present from Home while the sheet is up and nothing opens.
- **`StatefulItem<T>`** bridges getter/setter closures to a `Bool` for toggles backed by manager calls. Change its `state` on a copy and write that back (`setRule(at:isOn:)`): writing it in place inside an array crashes.

## Conventions

- **`"key"~`** is `String(localized: "key")`. It takes only a literal; a key built at runtime uses `Bundle.main.localizedString(forKey:value:table:)`.
- **Text that isn't translated is never a string literal where SwiftUI expects a key** (`Text`, `Label`, a control's title), or the build adds it to the String Catalog as an untranslated entry. Fixed text comes from `UntranslatedText`, text built from values uses `Text(verbatim:)`, a number uses `Text(n, format: .number)`, and an empty label is `{ EmptyView() }`.
- **Enums over structs for constant data:** `CaseIterable` enums with computed properties (see `FilterType`, `SmartFilterType`, `WhatsNewEntry`).
- **Extensions over repeated conditionals:** a check repeated at every call site becomes one extension method that takes the condition.
- **Naming:** `*Protocol`, `mock_*` (one per protocol in `Tests/Mocks/`), `*Manager`, `*View`.
- **Logging:** only `Log.debug` / `Log.error` / `Log.fault`, never `Logger` or `print`. Every new code path is logged by [docs/LOGGING.md](docs/LOGGING.md).
- **Core Data model:** `Resources/Simply-Filter-SMS.xcdatamodeld`; Int64 raw values mapped to enums in `SharedExtensions.swift`. **After any model change, deploy the CloudKit schema to production** (CloudKit Console → Schema → Deploy to Production) before release: development auto-evolves, production doesn't, and a missing field silently stops syncing in TestFlight/App Store only. Development learns a field only when a debug build on a device signed in to iCloud (never a simulator) exports a record that sets it; until then the deploy shows "no changes". Check the diff first: a record type deployed to production can never be removed.
- **A new model version ships only with an extension that can still read the previous one.** An update doesn't migrate the store: that happens the next time the app launches, and the Message Filter Extension can't do it (its access is read-only). Until then its load fails and every message is allowed. Before release, update a real iPhone from the live version and check filtering without opening the app.
- **In-memory stores never sync** (`cloudKitContainerOptions = nil`). With mirroring on, a save in an isolated test run throws `No eligible connection available`.
- **Renames never touch stored names:** a Core Data entity or attribute (`AutomaticFiltersRule`, `age`…) and the background task identifier keep their strings when the Swift name around them changes; changing one loses users' data or breaks sync. A `@StoredDefault` key is renamed only by adding the old→new pair to `DefaultsManager.migrateRenamedKeys()`.
- **`.sfsfilters` is the one filter-list format** for exports, AI lists and Community Lists. Exports and AI lists are `version` `2` so 3.2 refuses them: 3.2 requires `case` and `folder` on every record and would drop allow and regex filters. 3.3 reads `1` and `2`. Further changes are additive and optional. A field a record doesn't use is omitted, never a placeholder: regex records omit `case`, allow records omit `folder` (`exportKey(for:)` / `init?(exportKey:for:)`). Exports never write `name`.
- **The Community Lists guide's list tester** (`Extras/github-pages/index.html`) re-implements `.sfsfilters` validation in JavaScript: `FilterExportPayload(data:)`, `FilterListManager.invalidField(in:)` (with `String.listTextWidth` and the `CommunityListItem` width limits), `FilterTransferCandidate(record:)`, `FilterSignature.isDuplicate(of:)` and `Locale.listLocale(from:)`. A change to any of them updates the tester in the same commit.
- **What's New:** a new `WhatsNewEntry` bumps `currentWhatsNewVersion` **unless that version hasn't shipped yet.** An entry can be actionable (`actionTitle`); the presenting screen handles it in `onActionableEntryTapped`. Every entry has a `release`; the newest release sits above Earlier Updates and the rest are grouped by version, so a new release moves the old ones down.
- **Dark mode surfaces:** `AppDesign.Color`'s surfaces, not `Color(.systemGray6)`, which disappears in dark mode.
- **A ViewModel's `init` stores its inputs and reads only what the first frame shows.** Subscriptions, network loads and anything with a side effect go in `override func start()`, which `BaseViewModel` runs once through `startIfNeeded()`, called from the screen's `.onAppear`: `@State` keeps the first ViewModel and throws away the ones a parent's redraw builds, but their `init` has already run. Don't use `.task` for one-time loads either; it re-fires when view identity changes.
- **Identity:** use `Filter.uuid` for `ForEach` ids, `scrollTo`, new-item dots and `@FocusState`, not `NSManagedObjectID`. Cache row ViewModels on the parent by that UUID; never build them inside `ForEach`.
- **Delayed clears check identity:** `if self?.newlyAddedFilter == filter { self?.newlyAddedFilter = nil }`, so an earlier timer can't clear a later value.
- **List row animation:** `listRowBackground` doesn't animate or redraw: animations, timelines, per-frame values, new `.id`s and UIKit views inside it never reach the screen. Use `.overlay` or modifiers on the row content (a full-row fade is `revealHighlight`). For a new-item marker, use a small accent `Circle()` driven by local `@State` opacity, with both `.onAppear` (rows that appear with the flag set) and `.onChange(of:)` (rows already there), guarded against double-firing.
- **Motion started from `.onAppear` uses the scoped `.animation(_:body:)`,** never `.animation(_:value:)`. Inside `NavigationStack` a sheet's `.onAppear` runs before its content has its final width, so a value-based animation also animates that first layout: the text reflows from a narrow column and pieces fly in (What's New and Tip Jar, 2026-12-18).
- **Home row height:** never change Home's row spacing with `listRowInsets(.vertical, …)`. Going back to Home (button or swipe) can lock the app in an endless layout loop between the large title collapsing and the list's scroll offset. To make a row shorter, put a negative vertical `.padding` on the row content.
