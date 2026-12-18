# Main-thread data access, enforced by the compiler

Goal: code that uses the app's database from a background thread doesn't build. **Marking done 2026-12-18 (`c9f8e2c`, branch `screen-by-screen-modernization`) as Step 0 of `screen-by-screen-modernization.md`;** what's left is under *Status*.

## Why

Four of the six bugs behind the past year's crash logs (read 2026-12-13) were the same mistake, using the database off its thread, in four places:

| Where | Fixed in |
| --- | --- |
| Message Filter Extension, evaluating a message | 3.1.4 (`5a55602`) |
| iCloud sync events reading the fingerprint | 2.2.1 |
| AI list refresh reading and saving the cache | 3.3.0 (`f0afa56`) |
| Inactivity reminder check reading the languages | 4.0.1 (`1de6e20`) |

Each was fixed where it was found, so nothing stops a fifth. `ConcurrencyDebug 1` in the schemes stops the app on this mistake, but only on code that runs.

## Decisions

- **`@MainActor` on the protocols and classes that touch the database,** starting with `PersistenceManagerProtocol` and `PersistenceManager`, then everything that calls them.
- **Not default main-actor isolation for the whole target** (`SWIFT_DEFAULT_ACTOR_ISOLATION`). `Shared with Extension/` and `MessageEvaluationManager` also compile into the extension, so the same file would mean different things in each target. It would also move the services' network work to the main thread.
- **Not a background context.** No measured need, and it adds the merging and threading this plan removes.
- **Stay in Swift 5 mode.** Swift 6 mode is a separate project. The spike below shows it adds little for this mistake.
- **No behavior change.** Anything that changes what runs when is a bug in the migration.

## What the compiler catches

Checked 2026-12-13 with Swift 6.4.2 on a scratch file, with a `@MainActor` store:

| Mistake | Swift 5 mode (today) | Swift 6 mode |
| --- | --- | --- |
| Use from a plain function of an unmarked class | error | error |
| Use from an `async` function or `Task` of an unmarked class (the list refresh and inactivity bugs) | error | error |
| Use inside `DispatchQueue.global().async` | warning | warning |
| Use inside `addObserver(… queue: .main)` (safe, but the compiler can't tell) | warning | warning |
| `AppManager.shared` as a default argument of an unmarked function | warning | error |
| **Use inside a Combine `sink` with no `receive(on:)` (the sync event bug)** | **nothing** | **nothing** |
| **Reading a fetched object (`Filter`…) on another thread** | **nothing** | **nothing** |

- So the warnings count: the work is done only when the app target has none of these warnings left.
- `-Werror ActorIsolatedCall` did not turn the warnings into errors. `SWIFT_TREAT_WARNINGS_AS_ERRORS` wasn't tried.
- The last two rows stay covered only by `ConcurrencyDebug` and review.

## What changes

**Marked `@MainActor`** (protocol and class):
- `PersistenceManager`, `FilterListManager`, `SmartFilterManager`, `FilterTransferManager`, `StayReachableManager`, `SearchManager`, `FlowManager`, `SchedulingManager`, `NetworkSyncManager`, `DebugDataManager`.
- `AppManager`, because it creates them, and `BaseViewModel`, which every screen's ViewModel but `ToastView`'s inherits from.
- The method-level `@MainActor`s in these types then go away.

**Stays unmarked:** the services, `DefaultsManager`, `TipJarManager`, `Log`, and everything in `Shared with Extension/`.

**Needs care:**
- **`MessageEvaluationManager` can't be `@MainActor`:** iOS calls the extension off the main thread, and `performAndWait` is its protection. Only its app path (`.persistence`) reads `persistenceManager.context`, inside `MainActor.assumeIsolated`. That stops the app if it's ever called off the main thread.
- **`PersistenceManagerProtocol` also compiles into the extension.** The extension never calls it, so marking it must not change the extension's behavior.
- **`FilterTransferManagerProtocol.swift` also compiles into the extension,** with the `.sfsfilters` types. Mark only the protocol; the types stay free, because the extension decodes lists off the main thread.
- **`AppManager.shared` as a default argument** (31 places): fine once the function's own type is marked. `HTTPService` has two and stays unmarked, so it needs its own answer. `FilterListService` and `ReportMessageService` also read `networkSyncManager.networkStatus` from background code, which will need an `await`.
- **`addObserver(… queue: .main)` closures** (12, in `FlowManager`, `SchedulingManager`, `AppHomeView`, `CommunityListsView`, `FilterListLanguagesView`): wrap the body in `MainActor.assumeIsolated`, as `FilterListManager.updateFilterListsWhenOnline()` already does.
- **`NWPathMonitor` and `BGTaskScheduler` call back on background queues.** `onNetworkChange` stays `nonisolated` and keeps its hop to main. The background refresh handler in `AppDelegate` has to hop before it touches `AppManager`, without delaying `expirationHandler`.
- **`deinit` isn't on the main actor.** `SchedulingManager` removes its observer there.
- **`@unchecked Sendable` and `@Sendable func`** on `CommunityListsView`, `FilterListLanguagesView` and `ReportMessageView` ViewModels: remove where no longer needed.

## Order

Each step builds, passes every unit test, and is reviewed on its own.

1. **Measure.** On a branch, mark only `PersistenceManagerProtocol` and `PersistenceManager`, build, and list every error and warning in this plan. No commit. If it's far beyond the list above, stop and rethink.
2. **Prepare, no annotations.** The background task hop, and a test that evaluates a message from a background queue with `MessageEvaluationManager(inMemory: true)`. No test does that today, and it's the extension's only guard.
3. **From the outside in:** `BaseViewModel` and `AppManager` first, then the managers, `PersistenceManager` last. Marked types can call unmarked ones, so most steps compile on their own.
4. **Clear the warnings** with the fixes above. Never silence one with `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency`.
5. **Tests:** mark the mocks and the test classes that use them.
6. **Prove it:** put back each of the four bugs, one at a time, and record what stops it: the compiler, `ConcurrencyDebug` or nothing.
7. **Docs:** add the rule to `CLAUDE.md` (database types are `@MainActor`; a Combine `sink` that touches them needs `receive(on: DispatchQueue.main)`; fetched objects never leave the main thread), then delete this plan.

## Risks

- **`assumeIsolated` crashes when the assumption is wrong.** Use it only where the queue is guaranteed (`queue: .main`, or the app's own evaluation path), never to quiet a warning.
- **Order at launch.** Adding a `Task { @MainActor in }` hop runs code a moment later. First run, What's New and toasts depend on order, so prefer `assumeIsolated` or a marked caller over a new hop.
- **App Intents on iOS 17.** The 4.0.5 launch crash came from the Siri language query. Launch on an iOS 17 simulator before release.

## Done when

- The app target has no main-actor warnings.
- All unit tests pass with `ConcurrencyDebug 1`, and the UI scenarios pass on iPhone and iPad before the release that carries this.
- Each of the four bugs, put back, is stopped by the compiler or by `ConcurrencyDebug`.

## Status (2026-12-18)

Done: every type in *What changes* is marked, the app and test targets build with no warnings, and all 537 unit tests pass, including a new one that evaluates a message on a background queue the way iOS calls the extension.

Departures, each for a reason:
- **`SWIFT_UPCOMING_FEATURE_ISOLATED_DEFAULT_VALUES` on the app target.** Swift 5 mode refuses `AppManager.shared` as a default argument even inside a marked type; this Swift 6 feature allows it. The default arguments nothing used (`HTTPServiceBase`, `TipJarManager`) were deleted rather than kept.
- **The background refresh handler runs on `.main`** (`register(… using: .main)`) instead of hopping. Everything still runs synchronously in the handler, so `expirationHandler` is set without delay. This is a behavior change: the handler used to run on a background queue while touching main-thread state.
- **Spotlight indexing uses the async `CSSearchableIndex` calls in a `Task`,** because the completion-handler form captured non-`Sendable` values. Delete-then-index order is kept.
- **The network monitor callback is a closure with `[weak self]`,** because a method reference can't be `@Sendable`.
- **`@Sendable` stays on `updateFilters()` and `refreshCommunityLists()`:** `.refreshable` needs it. `@unchecked Sendable` is gone from all three ViewModels.

The four bugs, put back:
- AI list refresh reading the cache from a detached task: **compiler error**.
- Inactivity check reading the lists from `DispatchQueue.global()`: **warning**. The original 4.0.1 bug was in an `async` function of an unmarked class, which is now an error.
- iCloud sync events reading the fingerprint in a `sink` without `receive(on:)`: **nothing at compile time**, as the table says. `ConcurrencyDebug` only.
- The extension evaluating a message: `MessageEvaluationManager` stays unmarked. Covered by the new background test and `performAndWait`.

Still open: a unit test run with `ConcurrencyDebug 1`, the iOS 17 launch check, the UI scenarios before release, and the question below.

## Open question for the owner

- Ship it alone in its own release, so any new crash is easy to trace? Recommended.
