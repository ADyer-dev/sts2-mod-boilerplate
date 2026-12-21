# 3. Project anatomy

What every file is for, and the one naming rule that the whole project hinges on.

## Layout

```
sts2-mod-boilerplate/
├── BoilerplateMod.csproj        build pipeline: compile, deploy, export pck (see 04)
├── BoilerplateMod.sln           solution file for Rider / Visual Studio; dotnet CLI does not need it
├── BoilerplateMod.json          mod manifest read by the game's loader
├── Directory.Build.props        shared msbuild defaults (MegaDot location); imports local.props
├── Sts2PathDiscovery.props      finds the game per platform; defines Sts2Path, Sts2DataDir, ModsPath
├── local.props.example          template for machine-specific overrides (copy to local.props, git-ignored)
├── project.godot                minimal godot project so MegaDot can import and export the resources
├── export_presets.cfg           the "ModPack" export preset used by dotnet publish
│
├── BoilerplateMod/              packed resources; becomes res://BoilerplateMod/ inside the .pck
│   ├── mod_image.png            420x420 icon shown in Mod Settings
│   ├── images/                  card_portraits/, relics/, potions/, powers/ (see 05 for sizes)
│   └── localization/eng/        cards.json, relics.json, potions.json, powers.json, settings_ui.json
│
├── src/                         all C# code; compiled into BoilerplateMod.dll
│   ├── ModEntry.cs              [ModInitializer] entry point: logger, config, Harmony
│   ├── ModConfig.cs             settings shown in Mod Settings (BaseLib SimpleModConfig)
│   ├── Resources/Res.cs         res:// path helpers with placeholder fallback
│   ├── Content/
│   │   ├── Cards/               BoilerplateCard base + PrototypeSlash, PrototypeCalibration
│   │   ├── Powers/              BoilerplatePower base + CalibratedPower
│   │   ├── Relics/              BoilerplateRelic base + PrototypeCompass
│   │   ├── Potions/             BoilerplatePotion base + PrototypeTonic
│   │   └── Rules/               RestSiteBonusRule: a hook-only singleton
│   └── Patches/                 MainMenuReadyPatch: a Harmony postfix
│
├── scripts/                     check-env, rename-mod, package-release (.ps1 and .sh), pck-extract.py
├── docs/                        this guide
├── .github/workflows/           static validation (no game needed)
├── CLAUDE.md                    instructions for Claude Code and other coding agents
└── LICENSE                      MIT
```

Generated, git-ignored: `.godot/` (Godot import cache and the .NET build output under `.godot/mono/temp/`), `dist/` (release packaging), `local.props`.

## The id rule

The mod id, here `BoilerplateMod`, must be the same string in **five** places:

| Place | Why |
|---|---|
| `"id"` in `BoilerplateMod.json` | the loader's identity for the mod, dependency references, log lines |
| the file names `BoilerplateMod.{json,dll,pck}` | the loader looks for `<id>.dll` and `<id>.pck` next to the manifest |
| the resource folder `BoilerplateMod/` | the loader probes `res://<id>/localization/<lang>/<table>.json` |
| `AssemblyName` in the `.csproj` | produces `<id>.dll`; also `ModId` for the copy/export targets |
| the C# root namespace `BoilerplateMod` | BaseLib prefixes every model id with the **root namespace** upper-cased |

`scripts/rename-mod.*` changes all of them at once. Do not rename by hand.

## How ids and localization keys are derived

The game gives every model an id from its class name: `PrototypeSlash` becomes `PROTOTYPE_SLASH` (PascalCase split on capitals, upper-cased). BaseLib then prefixes models that inherit from its `Custom*Model` classes with the root namespace, so the final id is:

```
BOILERPLATEMOD-PROTOTYPE_SLASH
```

Consequences you will meet constantly:

| Thing | Value for `PrototypeSlash` |
|---|---|
| `Id.Entry` in code | `BOILERPLATEMOD-PROTOTYPE_SLASH` |
| localization keys | `BOILERPLATEMOD-PROTOTYPE_SLASH.title`, `.description` |
| art file stem (`Id.Entry.RemovePrefix().ToLowerInvariant()`) | `prototype_slash` |
| console / debug references | `BOILERPLATEMOD-PROTOTYPE_SLASH` |

The prefix keeps two mods that both add a `Strike` from colliding. Vanilla models have no prefix (`STRIKE_IRONCLAD`).

## The manifest

```json
{
  "id": "BoilerplateMod",
  "name": "Boilerplate Mod",
  "author": "YourName",
  "description": "Shown in Mod Settings and on the Workshop page.",
  "version": "v0.1.0",
  "min_game_version": "0.111.0",
  "has_pck": true,
  "has_dll": true,
  "dependencies": [ { "id": "BaseLib", "min_version": "3.4.10" } ],
  "affects_gameplay": true
}
```

| Field | Rules |
|---|---|
| `id` | required; PascalCase; no spaces |
| `name` | display name |
| `version` | semantic version, optional `v` prefix; other mods compare against it in their `min_version` |
| `min_game_version` | loader refuses to load the mod on older game builds and logs a warning when the field is absent |
| `has_dll` / `has_pck` | must match the files you ship; a declared-but-missing payload fails the load |
| `dependencies` | list of `{ "id", "min_version" }` objects; ids are manifest ids, not display names; the loader orders mods so dependencies initialize first and fails the mod if one is missing or too old. The old string-array form still loads but logs an error |
| `affects_gameplay` | `true` for anything that changes runs; `false` for cosmetic / UI / QoL mods so multiplayer lobbies do not flag a mismatch |

The build keeps the BaseLib `min_version` in sync with the NuGet package version it compiled against.

## The entry point

`src/ModEntry.cs` carries `[ModInitializer(nameof(Initialize))]`. The loader:

1. loads `<id>.dll` into an isolated load context and `<id>.pck` via `ProjectSettings.LoadResourcePack`,
2. finds the one class with `ModInitializerAttribute`,
3. calls the named **static** method once (instance methods are rejected with a log error).

If no class carries the attribute, the loader creates a Harmony instance named `<author>.<id>` and calls `PatchAll` for you. The explicit initializer is preferred because it gives you a deterministic place for config registration, logging and startup checks.

## What BaseLib does at startup

You never call `ModHelper.AddModelToPool` yourself. BaseLib scans loaded mod assemblies for `Custom*Model` subclasses, reads their `[Pool]` attribute and registers them with the game before the pools freeze. Cards, relics and potions need a pool; powers and singletons do not. A model without `[Pool]` (directly or inherited) throws at startup with a clear message.

## Which files to commit

Commit everything except what `.gitignore` lists. In particular commit `project.godot` and `export_presets.cfg` (the export needs them) and the placeholder PNGs (the build needs at least one file per image folder). Do not commit `*.import` sidecar files or `.godot/`; MegaDot regenerates them during `dotnet publish`.

Next: [Build, publish, install](04-build-publish-install.md)
