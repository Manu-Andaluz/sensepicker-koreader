# Implemented features

This file tracks user-visible behavior and meaningful code added to SensePicker. Update it whenever a feature or substantial implementation change is completed.

## Current implementation

### KOReader dictionary popup action

- Added plugin metadata in `SensePicker.koplugin/_meta.lua`.
- Added a KOReader plugin entry point in `SensePicker.koplugin/main.lua`.
- Registers a **Meaning in context** action in the dictionary popup when KOReader exposes its dictionary button registration API.
- Hides the action for Wikipedia results and lookups without a word.
- The action captures up to 15 surrounding words through KOReader's selected-word context helper, combines them with the lookup word, normalizes whitespace, and caps the preview at 600 characters.
- The captured passage is currently shown in an informational popup. Dictionary sense extraction, the Jev provider call, and selected-sense presentation are not implemented yet.

## Not implemented yet

- Extract and normalize candidate senses from installed dictionary results.
- Send a typed sense-choice request through a Jev provider adapter.
- Display the selected dictionary sense while keeping normal dictionary results available as fallback.
- Handle missing candidates, uncertain choices, and provider errors.

## Update convention

Add completed behavior under **Current implementation** and move remaining work out of **Not implemented yet**. Keep entries factual and describe limitations that affect how the feature behaves.
