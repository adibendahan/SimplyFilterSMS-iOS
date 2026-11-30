# iPad: reopen the last screen

On iPad, the app reopens the detail screen that was open last instead of showing the "Select a category" placeholder. iPhone is unchanged.

## Behavior

- Only screens that open from Home's sidebar list are remembered: `Screen.opensFromHomeList` (AI Filtering, Community Lists, Allow List, Block List, Blocked Languages).
- "iPad" means Home's horizontal size class is `.regular`, the check Home already uses for the split view. No device-type check.
- The restore only fills an empty detail pane. Anything that claims the screen at launch still wins: first run, a deep link or file (`FlowManager`), What's New, a search push.
- If nothing was saved, or the saved screen no longer exists, the placeholder shows as today.

## Placement

- **`DefaultsManager`** (+ `DefaultsManagerProtocol`, `mock_DefaultsManager`): `@StoredDefault("lastSidebarScreen", defaultValue: "") var lastSidebarScreen: String`.
  - Store `Screen.tag`, not the raw value. `Screen`'s `Int` raw values follow case order, so adding a case would silently restore a different screen.
- **`AppHomeView.ViewModel`**, Public API:
  - `rememberSidebarScreen(_ screen: Screen)`: saves the tag when `screen.opensFromHomeList`, and ignores other screens.
  - `restoreSidebarScreen()`: when `navigationScreen` is nil and the saved tag maps to a sidebar screen, sets `navigationScreen`. Logs both paths per docs/LOGGING.md.
- **`AppHomeView`**: the only place that knows the size class.
  - Save: in the existing `.onChange(of: selectedScreen)` regular-width branch, call `rememberSidebarScreen` before clearing the selection.
  - Restore: once, when Home first appears in regular width. Not `.task`, which re-fires on identity changes; guard with a flag so it runs once per launch. This can't live in the ViewModel's `init` (where launch work normally runs) because the size class isn't known there.
- **`Screen`**: a lookup from tag back to a screen, if none exists yet (`Screen.allCases.first { $0.tag == tag }`).

## Open questions

- Should closing a screen on iPad clear the saved one, so the next launch shows the placeholder? Default in this plan: no, it keeps the last one that was opened.
- If the placeholder is never seen again in practice, does it still need its redesign (the animated empty state)?

## Tests

- `rememberSidebarScreen` saves sidebar screens and ignores others.
- `restoreSidebarScreen` opens the saved screen, does nothing when a screen is already open, and does nothing for an unknown tag.
