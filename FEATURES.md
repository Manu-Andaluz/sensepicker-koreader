# Implemented features

This file tracks user-visible behavior and meaningful code added to SensePicker. Update it whenever a feature or substantial implementation change is completed.

## Current implementation

### KOReader dictionary popup action

- Added plugin metadata in `SensePicker.koplugin/_meta.lua`.
- Added a KOReader plugin entry point in `SensePicker.koplugin/main.lua`.
- Registers a **Meaning in context** action in the dictionary popup when KOReader exposes its dictionary button registration API.
- Hides the action for Wikipedia results and lookups without a word.
- The action captures up to 15 surrounding words through KOReader's selected-word context helper, combines them with the lookup word, normalizes whitespace, and caps the preview at 600 characters.
- Extracts up to 8 ordered dictionary result entries from the popup, skips unusable and duplicate definitions, normalizes plain text and HTML definitions for candidate use, and caps each normalized candidate at 1,200 bytes without cutting a UTF-8 sequence. Each candidate retains its result index and original display text for mapping a later choice back to KOReader’s result. The action reports when no usable senses are present.
- Sends only selected words up to 120 bytes; longer lookups are skipped. It sends the bounded context and dictionary candidates with the word. No other book text is included, and lookup context is not stored.
- Calls TypeSafe Jev through `POST https://api.typesafe.ai/v1/systemone` using a typed choice question. The adapter checks that the response selects a submitted candidate, validates its confidence and per-candidate probabilities, confirms the probabilities sum to 1 within rounding tolerance, and confirms the selected candidate is tied for the highest probability. It does not accept generated definition text.
- Adds a SensePicker settings menu for saving or removing the TypeSafe API key in KOReader's local settings. The key is entered in a password field and is not logged by the plugin.
- Displays the chosen candidate's original plain-text dictionary definition in an informational popup over the existing dictionary popup. HTML definitions use bounded, tag-stripped text because KOReader's `InfoMessage` does not render dictionary HTML. If confidence is below 0.65, candidates or surrounding text are missing, the request fails, or the response is invalid, the plugin shows a concise status and leaves the normal dictionary results available. It does not send a word-only request when KOReader provides no surrounding text.

## Candidate extraction manual check

KOReader's current `DictQuickLookup` popup receives `results` as an ordered array of result tables. Each result has `dict`, `word`, and `definition`; HTML dictionaries also set `is_html`. The plugin extracts candidates from this verified popup shape. Check with a plain-text dictionary, an HTML dictionary, repeated definitions from two dictionaries, and an empty/no-result popup: order should remain stable, duplicates and placeholders should be omitted, and each candidate's `result_index` should still point to its source entry. A missing or malformed `results` field should yield zero candidates without affecting the popup.

## Current limitations

- Confidence below 0.65 is treated as uncertain. This is an initial product threshold, not a provider guarantee.
- The API key is stored in KOReader's local settings store. KOReader's own settings storage protections apply.
- Live service behavior and on-device popup behavior have not yet been manually exercised on an e-reader.

## Update convention

Add completed behavior under **Current implementation** and move remaining work out of **Not implemented yet**. Keep entries factual and describe limitations that affect how the feature behaves.
