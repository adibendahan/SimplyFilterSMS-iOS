# Accessibility audit fixes

Its own branch, after the screen-by-screen modernization (2026-12-22). Not started.

`performAccessibilityAudit()` ran on every screen on iPhone on 2026-12-21, after the rewrite: 124 findings. It has not run on iPad. The audit didn't run on the code before the branch, but the branch changed no design-system colors, fonts or sizes, so these are taken as older issues.

- **Contrast, about 90** ("failed" or "nearly passed"), on every screen: secondary text, section headers, footers, the accent on light backgrounds, disabled buttons (Add Allowed Texts, Add, Report), Reset to Default. Color is design-system ground.
- **Dynamic Type "partially unsupported", 12:** About's app name, Home's "Your lists" and three rule titles, AI Filtering's and Community Lists' footers and headers, Country List's section headers, Stay Reachable's "English", Tip Jar's footer, Help's Siri tip. Ruled out for About's name: no size cap, no shrinking, and removing its `fixedSize` changed nothing. Section headers are drawn by the system list. Needs its own look.
- **Text clipped, 14:** About's Developer Notes twice, both not real: collapsed, it's the two-line peek, clipped on purpose; open, the note is taller than the screen (626 pt from y 381) and is counted as clipped. Real-looking: Tip Jar's three segment labels (name plus price in a segmented control), Community Lists' "Off", three Country List rows, Help's Siri tip, What's New (two, unnamed).
- **No description, 7:** Filter Editor's text field, Filter Tester's and Report Message's sender and message fields (they have identifiers but no label), one on Home. Fixable with existing strings; the wording needs agreeing on.
- **Hit area too small, 5:** the close (xmark) button on Filter Editor and Help, two in Community Lists, one in What's New.

Contrast fixes change the design system's colors, so they need approval first, with before and after renders.

Keep the toast window at `.normal`: any visible window above the main one blinds the audit's Dynamic Type and clipped-text checks.

Once every finding is fixed or listed by name as a known exception, the audit goes into each Regression scenario.
