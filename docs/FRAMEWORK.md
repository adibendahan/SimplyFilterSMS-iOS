# Framework & Services Layer

What the code doesn't tell you: ordering, rules and the reasons behind them. For signatures and file layout, read the code.

---

## MessageEvaluationManager

### Evaluation pipeline (first match wins)

1. **Allow filters** → `.allow`.
2. **All Unknown** rule → `.junk`. An absolute gate: only the user's own allows beat it.
3. **Deny filters** → the filter's folder. When several match, Junk wins, then Transactions, then Promotions.
4. **Language deny** (dominant body language via `NLLanguageRecognizer`).
5. **Smart rules** (links, numbers-only, short sender, email, emojis, country allowlist).
6. **AI list, then Community List, allow records** → `.allow`.
7. **AI list, then Community List, deny records** → the record's folder. Records are checked in file order and the first match wins, so list files keep `promotion` / `transaction` records after `junk` ones.
8. **No match** → `.allow`.

- **The user's own choices always come before any list record:** allow and deny filters, All Unknown, language blocks and smart rules. No AI or Community list can override them.
- The cache row is read once per message, before step 6, and only the lists whose language or `CommunityList` switch is on are decoded (`ActiveFilterLists`). Step 7 reuses it.
- A list record whose settings don't convert is skipped; a regex that doesn't compile doesn't match. Lists are stored as downloaded, so this is the only validation they get.
- **Sender + Text** checks the text and the sender on their own, so contains and whole-word filters can't match across the two. A regex is also tried on `body + " " + sender`: that's the string 4.0.2 and earlier match every Sender + Text filter against, and the only way one record can require both a sender and words from its text. Keep that string and its order.
- If the extension's store fails to load, the message is allowed with `storeUnavailable`: never block on our own failure.

### Two ways to build it

- **App:** `init(persistenceManager:)` reads `PersistenceManager.context` on every call, so it keeps working across `reloadContainer()`.
- **Extension / tests:** `init(inMemory:)` owns a read-only container, loaded synchronously in `init` (`shouldAddStoreAsynchronously = false`).

---

## PersistenceManager

### Fingerprint

It must cover everything the user can change and deliberately **excludes** `FilterListsCache` and `AutomaticFiltersCache`, so a list refresh never looks like a CloudKit change to `NetworkSyncManager`.

### Cache row

- 3.3 keeps the lists in `FilterListsCache` and never writes `AutomaticFiltersCache`. That entity belongs to 3.0–3.2 devices on the same Apple ID: 3.2 deletes every row of it when it saves and reads an unsorted first row, so the two formats can't share one entity.
- Until a `FilterListsCache` row exists (an update from 3.2, even one that hasn't launched the app), the app and the extension read the newest 3.2 row converted in memory (`FilterListsSnapshot(legacyEncoded:)`), with 3.2's matching rules. Its catalog has no `age`, so the first launch still downloads.
- `saveCache(_:)` updates the newest row and deletes any others. Two devices can each create a row before they sync.

---

## FilterListManager

### Refresh

- **When:** the first launch of each calendar day. Offline, it waits for the device to come online, and later launches that day retry until a check reaches every list. Pull-to-refresh works at any time, and the background task runs when iOS decides, no earlier than `kUpdateFilterListsMinDays` apart. A readable cache's `age` marks the day done and syncs through iCloud, so a check on another device counts for this one. A cached catalog with no lists doesn't mark it done.
- **Never:** the extension, or turning a language on. Every list in the catalog is cached, so a language works immediately and offline, and a switch synced from another device works before this app runs.
- Catalog first, then each list with its stored ETag: `304` keeps the section, `200` replaces it, a failure keeps the old one. Lists that left the catalog, and have no `CommunityList` row, are dropped. A curated list that leaves the catalog is dropped with its row, even when it's on.
- Saves once if anything changed. Otherwise `touchCache()`, except when a list failed, so the next launch retries instead of waiting days.
- Runs on the **main actor** (Core Data view context). A second caller joins the running refresh (`refreshTask`), so pull-to-refresh waits for the real result.
- **Community Lists** are the catalog's `curated-community-list` entries plus the URLs in `CommunityList` rows (added by the user). 4.0 reads its own catalog (`4.0.0/catalog.json`, `version` `2`); 3.3 keeps reading `3.3.0/ai/catalog.json`. An entry's `type` is `ai-filtering-language` (requires `language`) or `curated-community-list` (requires a valid `locale`, e.g. `en-US`); an entry missing its field is skipped. An untyped entry is AI Filtering, because a 3.3 device on the same Apple ID writes its untyped catalog into the shared cache row. A curated list's `name`, `description`, `author`, `homepage` and `locale` come only from its catalog entry, never from the file, so the list's author can't change how it's shown. Both kinds are cached and refreshed like AI lists; a `CommunityList` row only holds the URL and the switch. A 3.3 refresh drops Community Lists from the shared cache row until a 4.0 device refreshes again; a cached catalog older than `currentVersion` counts as not checked today, so that happens on the 4.0 device's next launch.
- Posts `.filterListsUpdated` only for a real change: a list added or removed, or different filters.

---

## NetworkSyncManager

### Sync monitoring

- An import posts `.cloudSyncOperationComplete` (toast + refresh) only when the fingerprint changed.
- `AppHomeView.startMonitoring` compares fingerprints once on its own, in case the import finished before the observers were registered.

### Recovery

`reloadContainer()` runs only on a genuine reconnection: `NetworkStatus.isReconnection(from:)`, which is `.offline` → `.online` and nothing else. A failed setup is recorded as `syncStatus = .failed` for the UI and otherwise left alone.

**`.unknown` is not a network state.** It means the path monitor hasn't reported yet, so leaving it is a first report, never a reconnection. Treating it as one called `reloadContainer()` during CloudKit setup on a fresh install, tore down the store and aborted the initial import: no filters for the whole first session, and duplicates after relaunch. Present from 2022-02-09 until `dc22149`; pinned by `NetworkStatusTests`.

**Never retry a failed setup with `reloadContainer()`.** It destroys the `NSCloudKitMirroringDelegate` that is already running Core Data's own backoff, and **one** teardown is enough to lose the initial import on a fresh install. A setup retry was tried (`0ac0579`), disabled, then deleted. Core Data retries setup itself.

`reloadContainer()` resets the view context, which invalidates every managed object, then posts `.persistentStoreReloaded`. Any screen that holds Core Data objects applies `.persistentStoreReload(self.model)`.

---

## FilterTransferManager

### `.sfsfilters` rules

One format for exports, AI Filtering lists and Community Lists.

- **Compatibility:** exports and AI lists are `version` `2`, which 3.2 refuses as a whole: it requires `case` and `folder` on every record and would otherwise drop every allow and regex filter. 3.3 reads `1` and `2`. Further changes are additive and optional.
- **Omitted fields:** regex records have no `case` (the pattern decides) and allow records have no `folder`. Import fills in `.caseInsensitive` / `.junk`. Older files that still have them import fine.
- **`name` / `description` / `author` / `homepage` / `locale`** are for published lists. Exports never write them; list creators add them by hand. A list added by URL needs all five (an `https` homepage and a valid `locale`); a curated list's file needs none. A Community List ignores `forceClearBeforeImport`.
- **Language blocks (`denyLanguage`) aren't transferred.** They're a preference, not a filter (`FilterType.isTransferable`). Exports leave them out. Imports skip them silently: they aren't counted as invalid, because a 3.2 export legitimately contains them. A `forceClearBeforeImport` entry for them is ignored, so a file can't wipe them.
- **Validation:** `FilterTransferCandidate.init?(record:)` is the only path, for imports and for AI list records in the extension alike. It drops bad records one at a time. Imports also require `isImportable` (the regex compiles). The extension skips that: a bad regex simply doesn't match, and checking it would compile every pattern twice per message. The extension checks a record's `type` before converting it, because it scans the lists twice per message (allow, then deny).

### Sessions

- Import and export share one in-flight picker (`pendingPreview` / `pendingKind`).
- An import with nothing new still goes through `recordLaunch(.filterImport)`; Home then shows the "nothing to import" alert instead of the sheet.
- `deleteExportFile` only removes a `.sfsfilters` file inside the temp directory, so it can never delete a user's file.

---

## FlowManager

Order and occupancy are in `CLAUDE.md`. Beyond that:

- `recordLaunch(.enableExtension)` returns `false` during first run, since that sheet is already showing. The last successful launch wins.
- Automatic What's New is skipped when the session started as first run or a launch claimed it.

---

## SchedulingManager

### Background refresh

- One `BGProcessingTask`, not an app refresh task: processing targets idle and overnight windows, which suits an app that's rarely opened. `earliestBeginDate` is now + `kUpdateFilterListsMinDays`.
- Registered in `AppDelegate.didFinishLaunching` (iOS requires it before launch returns). Submitted from `onAppLaunch()` and again at the top of every wake.
- The Message Filter Extension never fetches; only the app does.

### Inactivity reminder

- One repeating calendar notification at `kInactivityReminderHour`, on yesterday's day of month capped at `kInactivityReminderLatestDay`: today's day would fire again the same evening, and a day past 28 skips short months.
- **Only** the `scenePhase` `.active` hook moves the clock. iOS runs `didFinishLaunching` for background wakes too, so nothing on the launch path may touch it.
- Cancelled when AI Filtering goes off (`.filtersStateChanged`).

### When to ask

- AI Filtering is on, it's not the first session, alerts aren't already allowed, fewer than `kInactivityNotificationMaxAsks` declines, and at least `kInactivityNotificationMinSessionsBetweenAsks` sessions since the last one.
- A remembered grant is what lets a later revoke in Settings be noticed; then the decline history is wiped. A denial at the system prompt counts as a decline.

---

## Services

- **`fetchIfModified(request:)`** ignores the local URL cache (`.reloadIgnoringLocalCacheData`), so iOS's own cache can't hide a `304`. It sends `If-None-Match` only when there's an ETag.
- **`FilterListService`:** a catalog entry's `url` is relative to `URL.filterListCatalogURL` or absolute, so lists can live anywhere.
