# Filter editor: rows open the Add Filter screen

Approved direction (option C on the "Filter list row redesign" canvas): a filter row shows its text and a summary line; tapping it opens the Add Filter screen in an edit variant. Changes save only on Save. No Delete on the editor: swipe and Edit mode already delete.

## 1. Add Filter becomes the filter editor

**Rename first (its own step, no behavior change):**
- `AddFilterView` → `FilterEditorView` with `XcodeMV` (file, struct, `ViewModel`, preview). `Screen.addAllowFilter` / `.addDenyFilter` keep their case names and raw values; only what they build changes.
- `Tests/AddFilterViewModelTests.swift` → `FilterEditorViewModelTests.swift`.
- Log lines say "filter editor" instead of "add filter". `TestIdentifier` raw values stay (`addFilterConfirmButton`, `filterText`, `expandButton`) so UI tests keep working.
- `docs/SCREENS.md`: the `AddFilterView` section renamed.

**The ViewModel gets a mode:** `enum Mode { case add(FilterType), edit(Filter) }`, passed in `init` instead of `filterType`. Every difference below reads the mode; no second ViewModel.

| | Add (today) | Edit |
| --- | --- | --- |
| Title | Add Allowed / Blocked Text | new copy: Edit Allowed / Blocked Text |
| Fields | empty, defaults | prefilled from the filter: text, folder, target, matching, case |
| More / Less | shown, remembered (`isAddFilterExpanded`) | hidden; all pickers always shown; the remembered value is untouched |
| Bottom button | Add | Save (new string) |
| Button enabled | text ≥ minimum, not duplicate, valid regex | the same, **and** something changed |
| Duplicate check | against every filter | against every filter except this one |
| Keyboard | text field focused after 0.7 s | not focused on open |
| Siri tip | shown until dismissed | never |
| After the button | `onAdded`, `offerStayReachable()` | `onSaved`; no Stay Reachable offer |
| Regex | can pick Regex | can't switch to or from Regex: a regex filter shows no matching picker (text, regex tester, target, folder); any other filter's matching picker offers only Contains and Exact |

- `didAddFilter` (hides the duplicate warning right after adding) becomes `didSave`, used by both.
- `GlassPicker` (`View Layer/Components/`) draws every case of its enum, so it gains a way to limit its options (`options: [T]`, defaulting to all cases) for the Contains / Exact picker. Today's row menu filters out Regex the same way.
- "Something changed" compares the five fields with the filter's values at open.
- Presentation: **pushed** from the list, as in the mock (not a sheet). Add stays a sheet. `FiltersView.ViewModel` owns the editor's ViewModel (`@Published var filterEditorViewModel`) and pushes it with `.navigationDestination(item:)`: the sheet-callback ownership pattern from CLAUDE.md, with a push instead of `.sheet(item:)`. Save pops back to the list.
- Edit mode has iOS's back button, not the close `xmark`, and no `NavigationView` of its own (Add keeps both).
- **iPad:** Home's detail column builds the screen with no navigation stack (`AppHomeView`, `detail:`). If the push doesn't happen there, the detail gets a `NavigationStack`, Apple's documented way to push inside a split view's detail column. On iPhone the split view collapses into one stack and the push works as it is. Check on iPhone and iPad once built.

**Persistence:**
- New `updateFilter(_ filter:, text:, denyFolder:, filterTarget:, filterMatching:, filterCase:)` writes all fields in one save (one sync, one announce) and refuses a duplicate with `isDuplicateFilter(_:excluding: filter)`, as `updateFilter(_:filterText:)` does today.
- `isDuplicateFilter(text:filterTarget:filterMatching:filterCase:)` gains `excluding: Filter?`. Without it, fixing only the case of a filter's own text ("adid" → "Adid", case-insensitive) would warn that it duplicates itself.
- Deleted, no callers left: `updateFilter(_:denyFolder:)`, `(_:filterMatching:)`, `(_:filterCase:)`, `(_:filterTarget:)`. `updateFilter(_:filterText:)` stays for inline editing and Stay Reachable.
- `PersistenceManagerProtocol` and `mock_PersistenceManager` follow.

## 2. The list

**A row now shows:**
- The text: `plain`, monospaced for regex, as today.
- A second line in `tiny` / `textSecondary` that reads as a sentence (`filterSummary_*`, one per target and matching), with ", capitals must match" when case sensitive and " · <folder>" on the Blocked list. Every row shows it, so all rows are the same height. **Departure:** the plan joined the option names; the owner chose sentences (2026-12-02).
- A leading icon in Home's 28 pt icon column showing where the filter looks (`FilterTarget.icon`), in the list's color, orange for regex. Chosen over a folder icon on Blocked so both lists mean the same thing.
- The summary sits above the text and ends with a colon (`filterSummary_lead`); no "this". The row is not trimmed: with the caption on top, Home's `secondLineSqueeze` made it cramped (owner, 2026-12-02). The new-item dot sits in the row margin left of the icon.
- The new-item dot, search reveal highlight, swipe to delete and Edit mode selection stay.
- Tapping the text edits it in place, as today. Tapping anywhere else in the row (the summary line, the empty space, the chevron) opens the editor. The text's tap area ends where the text ends instead of filling the row (today `EditableText` is `maxWidth: .infinity`); a short text keeps at least a 44 pt tap area. The chevron is iOS's own disclosure indicator.
- While the text is being edited, the rest of the row doesn't open the editor: the first tap outside ends editing, as the list-wide tap does today.
- Blocked Languages rows are unchanged: the language name and its folder button, no summary, not tappable. **Departure:** the plan first said language rows had no options, but their folder button is the only way to change a language filter's folder, so it stays, and so does that list's "Language / Folder" header.

**Goes away:**
- The option chips and their four menus (`targetMenu`, `matchingMenu`, `caseMenu`, `folderMenu`, the pickers inside them).
- The collapsed single-button menu and the `•••` menu's "Collapse options / Expand options" item; `setFilterOptionsCollapsed`; the `isFilterOptionsCollapsed` default (moved to `removeDeletedKeys()`, dropped from `reset()`, the protocol and the mock); the strings `filterList_menu_collapseOptions` / `filterList_menu_expandOptions`.
- The "Text / Options" column header. **Departure** (owner, 2026-12-02): the import/export preview rows now match the list rows, so `AdaptiveColumnHeader`, `FilterRowOptionChip` and the `filterList_text` / `_options` and `a11y_filterRow_target/match/caseLabel` strings are deleted too.
- The row ViewModel's per-option update methods: the editor saves and calls back to the list. Its text update and `onUpdate` stay for inline editing.

**Stays:** inline text editing in the row (`EditableText`, its live duplicate / invalid-regex badges, the list-wide tap that closes the keyboard, and so the Add button's `highPriorityGesture` from `34c9021`), the regex section, the empty state, the footer, the Add button, bulk delete, `persistentStoreReload`.

## Accessibility
- A row reads as one button: "Pharmacy, Contains, Sender, Case Insensitive", with an edit hint.

## Copy (English proposed, then `/add-localized-text`)
- Edit Allowed Text, Edit Blocked Text, Save, the row's accessibility hint.

## Tests
- Unit: the rename; editor mode tests (prefill, Save disabled until a change, duplicate ignores itself, case-only fix of its own text allowed, save writes every field once, no Siri tip or Stay Reachable offer in edit); `FiltersViewModelTests` drops the collapse test and checks that tapping a row creates the editor ViewModel; `PersistenceManagerTests` for the combined update and `excluding:`.
- Scenario Tests (`FilterListScreen`): rows are still found by their text field. Add an edit scenario. Run on iPhone and iPad only when asked.
- Screenshots Automation: `FilterScreens` doesn't touch the rows, but store screenshots 03/04 show this list and will look different on the next capture.

## Order
1. Rename. Builds, tests pass.
2. Persistence: combined update and `excluding:`.
3. Editor modes.
4. List: new row, sheet, removals.
5. Copy and translations.
6. Docs (`SCREENS.md`), tests, delete this plan.

## Left after the build (2026-12-01)
- The push didn't happen on iPhone (owner's check, 2026-12-01): Home's detail column had no navigation stack. It now builds each screen inside a `NavigationStack`. Not seen on screen yet, on iPhone or iPad; also check that every other screen pushed from Home still looks and backs out as before.
- Not seen on screen yet: the row's two tap areas, VoiceOver on the summary line.
- No edit scenario added to Scenario Tests: it would ship unrun. Add it when the scenarios are next run.
- Hebrew copy for the new strings not reviewed by the owner yet.

## Row design as built (2026-12-02, owner's choices)
- One line: where-it-looks icon (list color, regex too), the text, then grey icons only for what isn't the default (exact match, case sensitive), then the chevron. The sentence summary (`filterSummary_*`) is now only the VoiceOver label.
- The Blocked list has one section per folder (Junk, Transactions, Promotions; empty folders hidden). The separate Regex section is gone on both lists: regex filters sit with the others.
- Blocked Languages (owner, 2026-12-02): one list, no header. A row is the folder icon in the list color and the language name; nothing on it is tappable. Swiping shows Delete and Folder (like Mail); Folder opens a short sheet titled with the language: the three folders as rows, a checkmark on the current one (like Mail's Move). The folder button is gone. **Departure** from the line above that kept language rows unchanged.
