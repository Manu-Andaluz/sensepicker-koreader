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
- The captured passage and candidate count are currently shown in an informational popup. The Jev provider call and selected-sense presentation are not implemented yet.

## Candidate extraction manual check

KOReader's current `DictQuickLookup` popup receives `results` as an ordered array of result tables. Each result has `dict`, `word`, and `definition`; HTML dictionaries also set `is_html`. The plugin extracts candidates from this verified popup shape. Check with a plain-text dictionary, an HTML dictionary, repeated definitions from two dictionaries, and an empty/no-result popup: order should remain stable, duplicates and placeholders should be omitted, and each candidate's `result_index` should still point to its source entry. A missing or malformed `results` field should yield zero candidates without affecting the popup.

## Not implemented yet

- Send a typed sense-choice request through a Jev provider adapter.
- Display the selected dictionary sense while keeping normal dictionary results available as fallback.
- Handle missing candidates, uncertain choices, and provider errors.

## Update convention

Add completed behavior under **Current implementation** and move remaining work out of **Not implemented yet**. Keep entries factual and describe limitations that affect how the feature behaves.
