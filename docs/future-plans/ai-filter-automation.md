# AI Filtering lists: a private repo, measured updates, run weekly by one Xcode command-line tool

Every change to the AI Filtering lists is decided by measurement, not judgment. Lists, rules and tooling move to a private repo `adibendahan/simplyfilter-ai-lists` (created, empty), cloned to `~/Developer/iOS/simplyfilter-ai-lists` next to the app. Each step is a subcommand of `ai-lists`, a macOS command-line tool target in the repo's one Xcode project, `SimplyFilterAILists.xcodeproj`, with fixed inputs, outputs and rule files. `ai-lists weekly` runs them in order and stops at the approval table, so nothing is guessed on the next run. The only judgment left to Claude is choosing records from the miner's output, each with a written reason.

No packages, no package managers, no Python, no shell build scripts. The project is built, tested and run only through Apple's Xcode MCP, like the app: never `xcodebuild`, `swiftc` or a hand edit of the project file. AWS goes through the `aws` CLI, called from Swift.

## Findings this plan rests on (measured 2026-12-05)

- **Every active list runs on every message, whatever its language.** All allow records run first, then deny records, list by list. The first match wins.
- **`exact` only looks at the first place its text appears.** If that spot is inside a longer word, the record misses.
- **Local lists equal the live S3 lists**, last updated 2026-10-29. They are gitignored in the public app repo, so they have no history.
- **About 1,000 reports arrive a month.** 13% are noise: bare "Stop", unsubscribe confirmations, `[call]`.
- **The lists catch 66%** of the meaningful spam reported since the last update (768 of 1,158).
- **Users rescued 17 legit texts that the lists junked.**
  - `en` records responsible: `(?i)\border` (7), `Expire`, `Check`, `Stop`, `Remove`, `For you`, `Request`.
  - `ar` record responsible: `VIP`.
  - The other "allow" reports are political texts that some users want.
- **`Stop` is the only catch for 13% of the meaningful reports** (261 of 2,039).
  - The pattern `(?i)\bstop ?(2|to|=) ?(end|quit)\W*$` recovers 204 of them, with no legit or allow hits.
  - The other 57 use the same "Reply STOP to opt out" wording as legit businesses.

## Repo layout

```
simplyfilter-ai-lists/           (private, git)
  CLAUDE.md                     points to ../Simply Filter SMS/docs/rules/ and this repo's workflows
  lists/3.3.0/ai/<lang>.sfsfilters, catalog.json
  lists/4.0.0/catalog.json      mirrors the S3 paths
  rules/noise.json, never_block.json
  legit/<lang>.json             hand-written samples, reviewed by you
  SimplyFilterAILists.xcodeproj targets ai-lists (macOS Command Line Tool) and ai-listsTests (XCTest)
  ai-lists/main.swift          only the subcommand dispatch
  Core/                        Models/, Managers/ + Protocols/, Commands/; member of both targets
  ai-listsTests/               tests, mock_* per protocol in Mocks/
  docs/workflows/review-reports.md, add-filter-language.md
  .claude/skills/review-reports, commands/add-filter-language
  local/                        gitignored: runs/<date>/, Messages-derived samples (the report archive lives in S3, not git)
```

- **Git is the list history.** Each approved Friday change is one commit, with the `changes.json` reasons in the message.
- **User content never enters git:** run outputs and the legit samples taken from your Messages. The report archive is a SQLite file in a private, versioned S3 bucket; S3 versions are its history.

## Subcommands (`ai-lists <command>`)

**`reports`** ports the rest of `report_batch.py` (`count`, `fetch`, `dismiss`, `delete`, `reset`) and its safety checks, reading the archive database instead of JSON files; review state moves to its `dismissed_reports` table:
- `dismiss` is local only.
- `delete` requires a verified archive whose count matches the live table, plus `--i-know-this-is-permanent`.

| Subcommand | In | Out |
|---|---|---|
| `archive` | `aws dynamodb scan`, or `--import <json>` | new reports added to `reports.sqlite` in the private bucket `grizz-apps-dev-sfs-reports-archive` (built and seeded 2026-12-05: 2,387 imported, 2,391 after the first scan) |
| `spam-set` | all archives + `rules/noise.json` | spam set with noise removed, grouped into campaigns (same text once links and numbers are stripped), with reports newer than the lists flagged as held-out |
| `legit-set` | "allow" reports (49 today) + your Messages texts from senders not in Contacts (read locally, never uploaded, committed or quoted; only counts reported) + `legit/<lang>.json` | legit set |
| `replay` | lists + spam + legit + active-list sets (`en`, `he`, `he+en`, all) | each message's result and deciding record; catch % and legit junked for each set |
| `gate` | replay of the live lists vs a candidate | **fails** if a campaign is lost without being named in `changes.json`, or if legit hits rise; prints the before/after table |
| `mine` | replay + `rules/never_block.json` (shorteners, `.gov`, carriers, banks) | uncaught campaigns by domain, sender and template, largest first; the records behind legit hits |
| `lists apply / upload` | `changes.json` (add, remove or replace, each with a reason) | apply: junk before promotion, sorted JSON, `exportedAt`. Upload: changed files only, each list before its catalog |

**`weekly`:**
1. Before approval: archive → spam-set → legit-set → replay → mine, then **stop** at the approval table.
2. After approval: `lists apply` → `gate` (must pass) → commit → `lists upload` → `reports dismiss`.

DynamoDB deletes keep the archive-verify-confirm rule from the app repo's `docs/rules/DATA_SAFETY.md`.

**Matching is the app's own code.**
- `FilterMatcher.swift` and `Log.swift` are file references into the sibling app checkout's `Shared with Extension/`, members of both targets. Nothing is copied, so the tool can't drift from the app; without the app checkout the project doesn't build. Until the owner adds the references in Xcode, `Core/AppCopies/` holds byte-identical copies.
- `Core/Models/AppTypes.swift` holds only the app types and `.sfsfilters` keys those files and the list parser need. The record parser mirrors `FilterTransferCandidate(record:)`; it can drift, because that initializer lives in a file that needs Core Data.
- `isMatching` moved, unchanged, out of `MessageEvaluationManager` into `FilterMatcher.swift` (approved; branch `ai-list-filter-matcher`, uncommitted; app tests 429 of 429).

## Code standard

The tool follows the app repo's `docs/rules/CODE_STYLE.md` exactly:
- **Comments:** only the file header and `//MARK:`.
- **Layout:** `Initialization` / `Public API (XProtocol)` / `Private` sections, explicit `self.` and `return`, `[weak self]` in escaping closures.
- **One decision per line;** one return outside the opening `guard`s.
- **No `@discardableResult`.**
- **Descriptive names.**
- **Protocols for the testable pieces:** AWS runner, archive store, list I/O, matcher.
- **Dependencies:** Foundation only.
- **Failures:** go through `Log.error` per `docs/LOGGING.md`. Printed tables are the tool's output, not logging.

## Build order (once the repo exists)

1. Clone `adibendahan/simplyfilter-ai-lists` to `~/Developer/iOS/simplyfilter-ai-lists`.
2. **App repo:**
   - Move `isMatching` into its own file; the app's tests must still pass.
   - Remove `Extras/review-reports/`, the `Extras/local/ai` references, and the list workflows and skills, leaving pointers to the new repo.
3. **New repo:**
   - `CLAUDE.md`, plus the lists and catalogs as the first commit, taken from S3 since local equals live.
   - `SimplyFilterAILists.xcodeproj`, created with the Xcode MCP. The two app file references, `Core`'s membership in `ai-listsTests`, and `ai-listsTests` in the scheme's Test action are set by hand in Xcode, which the MCP can't do.
   - `replay`, proven on one message, then on all.
4. `reports`, checked command by command against `report_batch.py`. Then delete the Python script and the `.venv`.
5. `spam-set`, `legit-set`, rules, and the `en`/`he` hand-written samples, which you review. Reading Messages needs Full Disk Access for `ai-lists`.
6. `gate`, `mine`, `lists`, `weekly`.
7. Rewrite `docs/workflows/review-reports.md` and `add-filter-language.md`, plus their skills, so every step is an `ai-lists` subcommand. Point the Friday task at the new repo.
8. Baseline report. Then the `en`/`he` cleanup as the first `changes.json` (the `Stop` replacement, the 17 legit hits). Then the backlog, campaign by campaign.

## Open questions

- **Political texts:** keep them in the junk lists, or move them to an opt-in list?
- **Languages with no list:** Persian (~150 reports), Chinese (90), Burmese (61).
