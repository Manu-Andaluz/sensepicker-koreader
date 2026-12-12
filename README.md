# SensePicker for KOReader

A KOReader plugin for choosing the dictionary meaning that best fits the sentence you are reading, using a System One decision model.

> **Status:** the plugin can preview selected-word context; dictionary sense extraction and model selection are still in progress.

## The idea

Looking up an ambiguous word such as *bank* should lead with the sense that fits its context:

- “I deposited money at the bank.” → a financial institution
- “We sat on the river bank.” → land alongside a river

SensePicker will use the reader's installed dictionary as the source of candidate meanings, then ask a decision model to choose among them using the selected word and its surrounding sentence. The chosen dictionary entry is shown first, with the normal dictionary lookup still available.

## MVP scope

- Add a **Meaning in context** action to the KOReader dictionary lookup flow.
- Read the selected word, a short surrounding passage, and candidate senses from the installed dictionary.
- Send a typed choice request to Jev and display the best matching dictionary sense.
- Keep the regular dictionary results accessible as a fallback, especially when the result is uncertain or the dictionary has no usable candidate senses.
- Start with Jev and English. Keep the provider adapter boundary small so other System One models can be added later.

## What the decision model does

A System One model returns a structured choice; it does not write a definition. SensePicker relies on the installed dictionary for sense text and uses the model only to select the sense that best fits the context. Dictionary coverage and quality affect the available candidates. Other models may use different endpoints, request constraints, or result formats, so each provider needs its own adapter and compatibility checks.

## Requirements and compatibility

- KOReader installed on a supported device.
- An installed dictionary that provides usable sense entries.
- Network access and a TypeSafe API key for the first Jev-backed MVP.

The plugin should use KOReader's plugin and dictionary-popup interfaces so the same code can work across supported KOReader devices. Kindle Paperwhite 12th-generation use depends first on whether the device's firmware can run KOReader; that installation constraint is separate from the plugin.

## Privacy

A lookup needs to send the selected word, limited surrounding text, and candidate dictionary senses to the configured model provider. The MVP should avoid sending the whole book, avoid storing lookup context by default, and make the network request clear to the reader.

## Planned project layout

```text
sensepicker-koreader/
├── README.md
└── SensePicker.koplugin/    # KOReader plugin source
```

## Development status

See [FEATURES.md](FEATURES.md) for the implemented behavior and remaining MVP work.

The plugin registers a **Meaning in context** dictionary-popup action and can capture a bounded passage around the selected word using KOReader's reading-context helper. It currently displays that passage for inspection; dictionary sense extraction and the Jev provider adapter are the next implementation steps. The linked AI Dictionary for KOReader is a useful reference for the general reading workflow; SensePicker has a narrower goal and uses its own implementation.

## License

Not chosen yet. Select a license before publishing or distributing the plugin.
