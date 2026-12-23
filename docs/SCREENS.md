# Screens

One sentence per screen on what it's for and how it's reached, plus the traps that aren't obvious from the code. MVVM conventions are in `CLAUDE.md`.

---

## AppHomeView
The main screen: AI Filtering, the smart rules, and the three user filter lists; everything else opens from its `•••` menu.
- `refresh()` reloads everything from the managers, and runs on every pop, sheet dismiss and relevant notification.
- `startMonitoring()` compares the store fingerprint with the UI once on its own, in case a CloudKit import finished before the observers were registered.
- The What's New sheet is marked seen on any user dismiss, swipe included, but not when a file or deep link replaces it (`isReplacingSheetForLaunch`).
- **Pushing from code on iPhone goes through the list selection (`selectedScreen`).** Setting `navigationScreen` alone only works on iPad, where the split view shows it; on iPhone nothing is pushed. Search requests its pushes through `searchPushRequest` for this reason.
- **A screen opened from search has no back button until it covers Home.** Going back while search is still closing leaves the navigation bar without its `•••` and titled "Search" until the next screen opens. Starting the push later avoids that too, but splits the opening into two visible steps.
- **Home's top bar holds only the pinned `•••`,** like every screen pushed from it; on iPhone the add-filter `+` sits in the bottom bar beside search. A top-bar `+` in another placement made both buttons jump on every pop back to Home, and a `ToolbarItemGroup` in the pinned placement shows only its first item.
- **The AI Filtering shield's glint timer lives in its own view (`ShieldGlintIcon`).** Inside Home it would redraw the whole screen on every tick, and an open menu flickers.
- **Search results that land on one item** go through `SearchManager`'s single pending focus, because `Screen` can't carry it. The destination takes it from its view's `.onAppear` (`revealSearchFocus()`), never from its ViewModel's `init`: Home builds a throwaway copy of the detail screen on every redraw, and that copy would take the focus. On iPad a search push gives the detail a fresh `.id` (`searchDetailID`), so a screen that's already open appears again and takes it. A new destination takes it the same way, or the focus waits for the next screen of that kind.

## EnableExtensionView
A generic step-by-step setup sheet, built with different steps for first-run onboarding, enabling the message filter, and enabling the Reporting Extension (`EnableReportingExtensionStep`).
- The steps animate in a loop; with VoiceOver on, all steps show at once and the loop doesn't run.
- `EnableExtensionStepView` uses `.task(id: isActive)` for its toggle, so a fast loop can't race an earlier activation.
- "Open Settings" opens the app's own page in Settings. Apple has no supported link to Messages → Unknown & Spam, and `openDefaultApplicationsSettingsURLString` lands on Default Apps, which isn't where the steps start. `App-prefs:` links risk App Review rejection.

## HelpView
Setup shortcuts, Siri tips, the FAQ link and contact, as a sheet from the menu.
- The "Get Started" rows ask Home (`onRequestScreen`) to present the setup sheet after Help dismisses.

## FAQView
The question list, pushed from Help.
- It's a `List` with one `DisclosureGroup` open at a time. A custom accordion in a `ScrollView` made the scroll position jump when a question opened.
- Help holds its ViewModel, so the open answer survives Help re-rendering.
- The close button ends the search before closing; on iPad, closing during a search leaves both ViewModels in memory.

## AboutView
App info, links and credits, as a sheet from the menu.
- Email opens the Mail composer, or copies the address with a toast when Mail isn't set up (always on the simulator). Help does the same.

## ChooseAccentColorView
The app tint picker, as a sheet from the Home menu only.
- Home builds it in the sheet content with `onAccentChanged`, so Home's tint changes live while the sheet is up. `Screen.chooseAccentColor.build()` has no callback.
- Home's `refresh()` doesn't reload the tint while this sheet is up, or it would overwrite the live change.

## CountryListView
Picks the countries allowed by the "country allowlist" rule, as a sheet from that rule's row on Home.
- Sorted in three groups, each by calling code: Israel, then countries whose main language is the device's, then the rest.

## StayReachableView
Adds allow filters for the person's name and street in English and other languages, as a sheet from the Stay Reachable toast or Home's Add Filter menu.
- Opening it, from either place, stops the toast for good (`didOpenStayReachable`). The toast shows at most twice, in different sessions, after a filter is added or a list or Smart Filter turned on.
- Each section is one language. The app's language is fixed and first; the others' headers are their language pickers. The second is English, or in English the first other phone language.
- "Already allowed" is Add Filter's duplicate rule for its own filters (exact matching, case-insensitive, all targets): a block or allow filter with the same text in any case, exact matching, all targets. The texts are read once when the sheet opens; nothing can add a filter while it's up.
- A section is drawn in its own language and direction when the app has its texts: the app's languages from the String Catalog, about 35 more from `StayReachableLocalizations.json`. That file is plain JSON on purpose: an `.lproj` for a language tells iOS the whole app is translated into it. A language that later gets a full app translation takes the catalog's texts first. The text fields stay in the phone's direction: under an overridden direction their alignment landed on the wrong side, so it's computed against the phone's.
- It remembers the filters it added by filter ID, on this device only (`stayReachableFilterIDs`), never the texts: a name and street don't go into settings or iCloud. Reopened, each field shows its filter's current text, with no "already allowed" or "entered twice" note until it is edited. Editing a restored field changes its filter, clearing it deletes the filter, and a filter deleted elsewhere leaves its field empty.
- Its buttons hide the keyboard before dismissing. Home presents it over a pushed list; dismissed with the keyboard up, that list's Back froze in a layout loop.

## FilterTesterView
Type a sender and a message and see the verdict live, as a sheet from the menu.
- A `ScrollView`, not a `Form`: a `Form` can't animate the row height when the result changes.
- A blank sender means "test the body only": the view model evaluates with a numeric stand-in sender that isn't itself filtered.

## FilterListLanguagesView
Pushed from Home; toggles AI Filtering per language.
- The entrance uses `entranceOnAppear` per row: a `List` builds its rows after the screen's `onAppear`, so a shared "has appeared" flag sets them at rest and nothing animates.

## CommunityListsView
Pushed from Home's first "Your lists" row; turns Community Lists on and off, removes the user's own lists, and opens Subscribe from URL.
- Curated lists can't be swiped away: removing one would only bring it back from the catalog.

## AddCommunityListView
The Subscribe from URL sheet: typing or pasting a link previews the list, and Subscribe saves the previewed file and turns it on.

## BlockLanguageView
A sheet that adds a "deny language" filter.
- It wraps itself in a `NavigationStack`; the pushed `FilterListLanguagesView` uses Home's.

## FilterEditorView
Adds an allow or deny filter as a sheet, or edits one pushed from its row in the list.
- The duplicate warning is computed live against Core Data; `didAddFilter` hides it right after adding, when the new filter would otherwise match itself.
- The "More/Less" state of the advanced options is remembered across launches. Editing always shows every option and leaves that state alone.
- Editing can't switch a filter to or from Regex: a regex filter shows no matching picker, any other offers only Contains and Exact.
- **The pickers' swipe-to-select (`HorizontalDragRecognizer`) is a UIKit pan installed on the picker's parent view,** so it gets the touch whichever option button was hit: taps still press the buttons and horizontal drags change the selection.
- `GlassPicker`'s VoiceOver stand-in keeps its own `spokenSelection`: SwiftUI never frees that part, and a direct binding would keep the editor's ViewModel with it.

## FiltersView
The list of one filter type (allow, deny or language), pushed from Home, with inline editing, swipe and bulk delete.
- **A row has two tap targets:** the text edits in place, the rest of the row opens the filter editor. The text's tap area is sized by a hidden copy of the text, because `EditableText` fills whatever width it's given. While a text is being edited, a tap elsewhere in the row only ends the editing.
- **The list-wide tap that closes the keyboard swallows taps on plain row buttons;** the Add button gets its own `highPriorityGesture` for that.
- The Blocked list has one section per folder; regex filters sit with the others.
- **Blocked Languages rows have their own swipe actions** (Delete and Folder). Adding any swipe action stops SwiftUI from synthesizing `onDelete`'s swipe-to-delete, so Delete there is a button of its own.
- **Reload trap:** section membership, row text and row options come from the row ViewModel's cached values, never the live `Filter`. Right after `reloadContainer()` resets the context, a `Filter` reads default values, so a row would jump to the Junk section.
- **`EditableText` crash trap:** after Return, ending the session, clearing focus and the business `onCommit` are deferred to the next main-loop turn. Return's `triggerPrimaryAction` still writes to the text field after `onCommit` returns, so rebuilding the `List` inside that callback crashes with `EXC_BAD_ACCESS`.
- In `EditableText`, the idle `TextField` stays in the layout at opacity 0, which keeps right-to-left text from shifting.
- **Empty state traps** (also Community Lists): the card sits in its own section and gets a fresh `.id` per appearance, or the list reuses the removed card with its old animation state and it comes back blank. The footer hides on `ListEmptyStateView.Presence.isActive`, not on the filters, or it fades out at the deleted row's slow pace. Adding a filter removes the card with no animation while the sheet still covers the list.

## ReportMessageView
Reports a message as junk or not junk to the backend, as a sheet from the menu, and closes itself after the thank-you.

## WhatsNewView
The release notes sheet, shown automatically once per What's New version (never in the first session) or from the menu.
- An actionable entry closes the sheet and lets the presenting screen open something, e.g. the Tip Jar or Community Lists via `pendingScreenAfterDismiss`.

## FilterTransferPreviewView
The shared picker for importing and exporting filters (`.filterImport` / `.filterExport`).
- Export presents the share sheet on top of the picker; the temp file is deleted when the picker closes.

## TipJarView
Optional tips through StoreKit, as a sheet from the menu, About, or a What's New entry.
- The signature is a localized image (`TipJarSignature`): every language shows the English one except Hebrew and Arabic, which read right to left and have their own. A new right-to-left language needs its own, drawn with an open-license handwriting font.
