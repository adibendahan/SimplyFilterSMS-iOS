# Design Rules

The decisions behind the UI. Sizes, fonts, radii and colors are in the code (`AppDesign.swift`, each type's `color`).

---

## Principles

1. **Use the design system.** Every font, color, spacing, size, opacity and radius in a view comes from `AppDesign` (`.font(.detail)`, `Color.text`, `AppDesign.Spacing.item`), never a bare number, a raw iOS text style or a raw system color. Aim to fit an existing name before reaching for anything else: a one-off value is a last resort, not a shortcut. When no name fits, ask before adding one (see the closed-system rule in [rules/PROCESS.md](rules/PROCESS.md)); a value only one screen truly needs is a named constant on that screen. Art (the empty-list drawings, the What's New orbit, confetti, the shield glint) keeps its own values.
2. **Feel like iOS Settings.** System list styles (`.insetGrouped`), standard toggles, segmented pickers and navigation.
3. **Adaptive colors only.** No hex values; light and dark mode must both work. For card or surface backgrounds, use `AppDesign.Color`'s surfaces, not `Color(.systemGray6)`, which disappears into the dark-mode background.
4. **Sheets for creating and input, pushes for lists and details.**
5. **Primary actions** use `FilledButton`; secondary and inline actions are text links in `.tint`.
6. **Overlays** use system materials, and Liquid Glass on iOS 26+.
7. **One icon style.** SF Symbols colored by meaning. The emojis rule is the only exception: a random emoji, tap to change.
8. **Explain in place.** Short gray text in or under a section explains a feature, with key terms in bold.
9. **Localize every user-facing string** with `~`.

---

## The accent color

The user can pick the app's tint (`ChooseAccentColorView`). Getting this wrong makes controls jump color, so:

- **Chrome that should follow the pick uses `.tint` (`ShapeStyle.tint`), never `Color.accentColor`.**
- **Toolbar `•••` menus and the close X pin `.tint(.primary)`.** They were never accent-colored and shouldn't start following the pick.
- **Meaning colors never follow the tint:** deny red, allow green, language cyan, AI Filtering and Community Lists indigo, the smart rule icons, delete red, and the red "block all unknown" toggle.
- `.optionalTint(nil)` sets `Color.accentColor` instead of no tint, so a `UISwitch` resets to the default color.
- **Every tappable list row adds `.background(ListCellHighlight())` to its label.** SwiftUI has no setting for the color of a pressed or selected row, so a row without it turns Apple's gray. Never add `listRowBackground` to the same row: it paints over the highlight.
- Dimmed navigation chevrons use `.accentColor(Color(.tertiaryLabel))`.

---

## Motion

- **Under Reduce Motion everything is a plain fade,** never an instant pop or a movement.
- **A sheet's entrance starts about 0.1s after the sheet opens,** while it is still sliding up.
- **SF Symbol replace effects ignore the animation's timing.** When an icon change has to finish in a set order with other changes, draw the icon (`StatusBadge` does).
- **Right-to-left mirrors hand-drawn shapes, not SF Symbols.** A drawn icon that stands in for a symbol pins `.leftToRight`.

---

## Smaller rules

- **Filter rows show only what differs from the default:** grey icons for exact match and case sensitive, nothing for contains or case insensitive. The leading icon says where the filter looks. The list rows and the import/export preview rows follow the same rule.
