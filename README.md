# Variant Configuration Framework

A Redscript engine that lets **any ArchiveXL variant mod** (apartments, props, world edits, and so on)
expose an in-world [Redscript Configuration Framework](https://www.nexusmods.com/cyberpunk2077/mods/30726)
(RCF) overlay to switch its variants, with **no UI code from the mod author**. You ship one JSON file;
the framework builds the panel, saves the choices, and toggles the variants live.

It is the Redscript equivalent of the CET + Native Settings + "apply script" setup, as an overlay you
can open while standing in the world.

## How it works

RCF on its own only *stores* values; it never touches the game world. This framework adds the missing
half: a provider whose `SetBool` / `SetInt` calls `WorldStateSystem.TogglePrefabVariant(...)` the
instant you flip a control, and re-applies everything on load. RCF still owns the UI and the saved
values (in `r6\storages\RedscriptConfigFramework\<modId>.json`); this framework never writes them.

## Requirements

Same chain as RCF, plus RCF itself:

- Redscript, Codeware, RedFileSystem, RedData, Input Loader
- Redscript Configuration Framework (RCF)

## For mod authors: ship one JSON file

Drop a single file into:

```
r6\storages\VariantConfigFramework\<modId>.variants.json
```

**The filename must end in `.variants.json`.** The framework only scans files with that exact suffix, so
a file named just `MyMod.json` is ignored and your panel will never appear. Use your mod's unique id as
the prefix, and match the `"modId"` field inside the file:

```
r6\storages\VariantConfigFramework\MyApartmentMod.variants.json   ->   { "modId": "MyApartmentMod", ... }
```

The framework scans this folder at session start, so no registration call and no `.reds` are needed
from you.

> **Panel not showing up?** The #1 cause is the filename: confirm it ends in `.variants.json` (not just
> `.json`) and sits directly in `r6\storages\VariantConfigFramework\`.

See the [`examples/`](examples/) folder for complete, real-world configs (the Tidy Your Trash
apartments) covering toggles, selectors, NIF interactions, and multi-section layouts.

### File shape

```json
{
  "modId": "MyApartmentMod",
  "displayName": "My Apartment Mod",
  "description": "Configure my apartment.",
  "tabStyle": "Classic",
  "tabs": [
    { "name": "Rooms", "sections": [
      { "name": "Kitchen", "rows": [

        { "kind": "group", "label": "Lighting" },

        { "kind": "toggle", "key": "lamp", "label": "Desk Lamp",
          "tooltip": "Adds a desk lamp.",
          "nodeRef": "$/#MyMod_Kitchen_Variants",
          "variant": "desk_lamp", "default": true },

        { "kind": "dropdown", "key": "counter", "label": "Counter Clutter",
          "tooltip": "Choose the counter style.",
          "nodeRef": "$/#MyMod_Kitchen_Variants",
          "options":  ["Tidy", "Messy", "Empty"],
          "variants": ["counter_tidy", "counter_messy", "counter_empty"],
          "default": 0 }
      ]}
    ]}
  ]
}
```

### The two bindable row kinds

| Kind | Binds | Extra fields | Effect |
|------|-------|--------------|--------|
| `toggle` | Bool | `nodeRef`, `variant`, `default` (bool) | Shows/hides that one variant |
| `dropdown` | Int (index) | `nodeRef`, `options`, `variants` (index-matched), `default` (int, 0-based) | Shows the selected variant, hides the rest |
| `toggle` (NIF) | Bool | `nifProject`, `default` (bool) | Enables/disables a Native Interactions Framework project |

`options` is what the user sees; `variants` is the ArchiveXL variant name at the same index. They must
be the same length.

A NIF toggle is a normal `toggle` row with a `nifProject` field instead of `nodeRef`/`variant`:

```json
{ "kind": "toggle", "key": "coffee_interaction", "label": "Coffee Machine Interaction",
  "nifProject": "MyMod_CoffeeMachine", "default": true }
```

NIF support is built into the base engine and reached by reflection, so it degrades gracefully: if the
user doesn't have Native Interactions Framework installed, NIF rows simply do nothing (no error, and the
engine still compiles and runs). It requires CET, since NIF itself is a CET mod.

Display-only rows need no binding: `group` (subsection header), `label` (static text). A `button` row
only resets to defaults in JSON mode. Several rows may share one `nodeRef`; each `variant` name is
toggled independently, so an "additive" toggle and a "one-of" selector can point at the same node.

### Migrating from a CET / Native Settings setup

- Mutually-exclusive selector -> `dropdown` (remember RCF indexes are **0-based**; a Lua
  `currentIndex = 1` becomes `"default": 0`).
- Additive on/off option -> `toggle`.
- Category -> a `section` (or a `tab`).

## Limitations

- **NIF toggles require CET + Native Interactions Framework** (they degrade to no-ops without it).
  Everything else is CET-free.
- **No keybinds or custom widgets.** RCF has no consumer keybind capture or arbitrary-ImGui row.
- **Buttons are reset-only** in JSON mode.
- Settings live in an F8 overlay, not the game's pause-menu settings screen.

## Install (engine)

Loose files: unpack `r6\` into your Cyberpunk 2077 game directory. The engine is
`r6\scripts\VariantConfigFramework\`. Each supported mod adds its own `*.variants.json` under
`r6\storages\VariantConfigFramework\` (the folder is created at runtime; the framework ships scripts only).

## For end users

You only need this if a mod lists it as a requirement. Install it once as a standalone dependency,
like RCF or Codeware. **Do not bundle it into other mods**: Redscript compiles all scripts together,
so two copies would be a duplicate-class error that breaks every Redscript mod.

## License

Licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). You may use, modify, and share
this mod and its source for any **noncommercial** purpose, as long as you credit the original creator.
Commercial use, including paid mods or selling, is not permitted.

## Disclaimer

This mod was developed with the assistance of an LLM. All in-game testing and code validation was
performed by a human. No rogue AIs were permitted through the Blackwall.
