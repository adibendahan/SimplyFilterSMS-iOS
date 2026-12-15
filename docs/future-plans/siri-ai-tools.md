# Siri AI: let Siri use the app's actions as tools

iOS 27.3 lets Siri AI pick an app's actions from normal conversation and fill in their values, instead of waiting for one of our fixed phrases. The app already has five Siri actions; this plan makes them available as tools. Existing phrases and Shortcuts keep working on every supported iOS version.

## Timing (checked 2026-12-15)

- **Today it's a Developer Preview.** It works in builds run from Xcode and for internal TestFlight testers, on 27.3 or later. It does nothing for external testers or App Store users.
- **App Store submissions open in spring 2027.** Apple gave no exact date and named no iOS version.
- **Apple says the API and Siri's behavior may change** during the preview.
- **Start early 2027.** Before starting, re-read both Apple pages below and update this section.
- **Who gets it:** devices that support Apple Intelligence, where Siri AI is available. 9to5Mac reports it isn't available on iPhone in the EU, or to users under 13.

Sources: [announcement](https://developer.apple.com/news/?id=gdk2umrf), [Developer Preview](https://developer.apple.com/documentation/appintents/siri-ai-developer-preview).

## When Siri can use a tool

When the request names the app, the app is on screen, or Siri has already found one of the app's items in search. "Block the word casino" works while the app is open; from elsewhere it has to be "block the word casino in Simply Filter SMS".

## Steps

Each step is useful without the next. Step 1 is the trial: stop there if Siri doesn't handle it well.

### 1. Check a Message
Changes nothing in the user's filters, so it's the safe first one.
- Add the tool conformance in a 27.3-only extension. Never put `@available(iOS 27.3, *)` on the intent itself: that would remove it from Shortcuts on earlier versions.

  ```swift
  @available(iOS 27.3, *)
  extension CheckMessageIntent: ToolIntent {}
  ```
- Add descriptions to the `message` and `sender` parameters. Siri chooses and fills tools from this text.

### 2. Add a Filter, Block a Language, Update Filter Lists
- The same extension on each.
- Descriptions for `list`, `text` and `language`. `text` has to say it's the word or phrase to look for, not a whole message.
- Make Add a Filter and Block a Language clearly different, so "block Russian texts" doesn't add the word "Russian".
- Block a Language needs no lookup work: `LanguageEntityQuery` already lists every language, which Siri can use.

### 3. Remove a Filter
- Siri's tools don't use `EntityStringQuery`, so Siri can't find a filter by its text today. Pick one mechanism, never both:

| | `EnumerableEntityQuery` | `IndexedEntity` (Spotlight) |
| --- | --- | --- |
| How Siri finds a filter | asks the app for all of them | searches Spotlight, without launching the app |
| Cost | runs app code on every lookup | the index must follow every add, edit, delete, import and iCloud sync |
| Privacy | filters stay in the app | filter texts are stored in the phone's Spotlight index |
| Apple's advice | small sets | preferred, especially for large sets |

- **Recommended: `EnumerableEntityQuery`.** It has no index to keep in sync and keeps filter texts out of Spotlight. Check it with a large imported list first.
- Keep `entities(matching:)`: Shortcuts still uses it.
- Keep the confirmation before removing.

## Copy

- New strings for the parameter descriptions: agree on the English first, then `/add-localized-text` for every language.
- The same text also shows in Shortcuts, so it has to read well for people too.

## Checking it

- Run `xcrun sirimetadataanalyzer` on the built app after each step, and once per language with `--language`. It reports unclear or missing descriptions.
- Unit tests in `SiriIntentsTests`: the filter lookup returns every filter, including language filters.
- Siri itself is checked by hand on the owner's iPhone, with a build run from Xcode: each action with the app open, then from the Home Screen naming the app, in English and one other language Siri AI supports.

## Release

- Don't announce it in What's New until it works for App Store users.

## Open questions

- Filter lookup: `EnumerableEntityQuery`, as recommended, or Spotlight?
- Can the tool conformance ship in an App Store build before spring? Apple says it's inactive there, but not whether App Review accepts it. Default in this plan: keep it on a branch until submissions open.

## Not in this plan

- **App skills** (`Skills.skillsbundle`), which teach Siri to combine several actions. Five simple actions shouldn't need them; revisit if testing shows Siri struggling.
- **Reporting a message through Siri.** It sends user content to our backend and needs its own decision.
