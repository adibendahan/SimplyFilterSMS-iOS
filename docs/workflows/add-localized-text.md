Use this skill every time you need to add new user-facing text to the app.

**Input**: A description of the string(s) needed, or context from the feature being built. If unclear, use AskUserQuestion to ask.

---

## Step 1 — Propose keys and English values

Based on the context, propose one or more key/value pairs following the app's naming conventions:

- Keys use `camelCase` with a screen or domain prefix (e.g. `autoFilter_`, `general_`, `addFilter_`, `lang_`, `notification_`, `a11y_`)
- English values must:
  - Match the tone of surrounding strings (friendly, concise, informal)
  - **Never use an em dash (—). Always use a hyphen-minus (-) instead.**
  - Keep UI strings (buttons, labels, titles) as short as possible
  - Preserve `%ld`, `%@`, `%1$@` format specifiers if needed
  - Use `**bold**` markdown only for long-form explanatory strings rendered in SwiftUI

Present the proposed keys and values to the user and wait for approval. Allow the user to adjust wording, rename keys, or add/remove entries before proceeding.

---

## Step 2 — Add the keys to the String Catalog

All app text lives in `Simply Filter SMS/Resources/Localizable.xcstrings`, shared by the app and the Reporting Extension. Code reads it with `"key"~`, which the build extracts. Edit the catalog only through the Xcode MCP's String Catalog tools, never by hand.

- Add every approved key with `StringCatalogWriteStrings`: `key`, `managementState: manual`, `sourceValue` (the English value) and a `comment` that tells the translator where the text appears and what each format specifier is.
- Write the code that uses each key (`"key"~`) and build, then set every key the build found to `managementState: automatic`, so it is flagged as stale once the code stops using it. A key the build can't see (a name built at runtime, or `#if DEBUG` code) stays manual.
- **Plural strings** (a count with different wording for 1 and many, e.g. "1 filter" vs. "%ld filters"): after adding the key, write the English plural forms with `StringCatalogWriteTranslation` (`variationTranslation`, locale `en`). A plural key never also exists as a plain string.

---

## Step 3 — Identify supported languages

Use `LocalizationStatus` for the project's languages; translate into every one except `en`.

Current supported languages (verify against the project):
`he`, `ar`, `es`, `fr`, `pt-BR`, `de`, `ja`, `ko`, `it`, `zh-Hans`

---

## Step 4 — Translate into all supported languages

Read `docs/localization/<code>.md` for each language first, and follow its grammar strategy, canonical terms and iOS system terms.

Load the `xcode-integration:translation` skill, then write every new key in every language with `StringCatalogWriteTranslation`. Plural keys use the language's own plural categories (`StringCatalogTranslationContext` lists the ones it needs).

**Rules that apply to every translation:**

- **Never use an em dash (—). Always use a hyphen-minus (-) instead.**
- Preserve all format specifiers exactly: `%ld`, `%@`, `%1$@` etc.
- Preserve `**bold**` markdown in long-form strings
- Preserve `\n` newlines
- Match the tone and register of existing strings in that language
- Keep translations as close to the English character count as possible — especially for buttons, labels, and titles

### iOS system terms

If any string refers to an iOS system UI element (folder names, app names, Settings labels, Messages app UI), use the exact term Apple uses in that language, because users look for the folder or setting by that name.

| App string context | iOS feature | How to verify |
|---|---|---|
| Junk folder | iOS Messages "Junk" folder | Messages app in target language |
| Transactions folder | iOS Messages "Transactions" folder | Messages app in target language |
| Promotions folder | iOS Messages "Promotions" folder | Messages app in target language |
| Settings app | iOS Settings app name | Home screen / Settings icon |
| Any other iOS UI element | Varies | Set device to target language and check |

### Untranslated items — keep exactly as English

- Brand names: "Simply Filter SMS", "iCloud", "iOS", "App Store", "VoiceOver", "Dynamic Type"
- Social handles: `@grizz_dev` etc.
- Proper names: "Adi Ben-Dahan"
- All emoji — keep exactly as in English source
- Phone calling codes: +1, +972, etc.

---

## Step 5 — Length constraint review

After translating all languages, flag any string where `len(translation) / len(english_source) > 2.0` (ignoring format specifiers in the ratio).

For each flagged string:
1. Show: key, English source (char count), translation (char count), ratio, language
2. Generate 2-3 shorter alternatives using idioms, abbreviations, or borrowings
3. For each alternative: char count + brief trade-off note

Present all flagged strings at once, then use **AskUserQuestion**:
> "I found N strings that are more than 2× longer than English. Review the options above — which approach do you prefer?"

Options:
- "Apply all suggested" — use the first/shortest alternative for every flagged string
- "Review one by one" — ask per string (batch up to 4 per AskUserQuestion)
- "Keep originals" — accept as-is

Apply chosen values. Also scan all translations for any em dash (—) and replace with hyphen-minus (-).

---

## Step 6 — Verify

For every language, `StringCatalogRead` with `query: translation.new` must list none of the new keys. Report any that do, then build.

---

## Output

Report:
- Keys added to English: list them
- Languages updated: list them
- Any strings flagged for length review and what was chosen
- Any iOS system terms used (and what was verified)
