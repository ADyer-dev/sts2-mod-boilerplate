# 4. Build, publish, install

## Two commands

| Command | Produces | Copies to `<mods>/<id>/` | Needs MegaDot | When |
|---|---|---|---|---|
| `dotnet build` | `.dll`, `.pdb` | `.dll`, `.pdb`, `.json` | no | code or manifest changed |
| `dotnet publish` | everything above plus `.pck` | all four files | yes | images, localization or scenes changed; first run; release |

Both take `-c Release` for optimized output. The game loads Debug builds fine and the `.pdb` gives readable stack traces, so Debug is the default for development.

## What the build does, target by target

Defined in `BoilerplateMod.csproj`; run `dotnet build -v n` to see them fire.

| Target | Trigger | Effect |
|---|---|---|
| `CheckDependencyPaths` | always first | fails fast with a clear message if `sts2.dll` is not where `Sts2DataDir` points |
| `SyncBaseLibVersionIntoManifest` | before compile | rewrites `dependencies[BaseLib].min_version` in the manifest to the restored NuGet version |
| compile | | `src/**/*.cs` against `sts2.dll`, `0Harmony.dll`, `GodotSharp` and the BaseLib package |
| `CopyToModsFolder` | after build | copies `.dll`, `.pdb`, `.json` into `<ModsPath>/<ModId>/` |
| `RequireGodotForPublish` | before publish | errors if `GodotPath` does not exist |
| `ExportPck` | after publish | runs MegaDot `--headless --import`, then `--export-pack ModPack <mods>/<id>/<id>.pck` |

Two environment details worth knowing:

- Godot compiles the C# project again during export. The `IsInnerGodotExport=true` variable set on that inner build disables the copy and export targets so the process cannot recurse or overwrite the deployed DLL with a different configuration.
- MSBuild reads environment variables as properties. `GodotPath`, `Sts2Path` and `ModsPath` can therefore be set in `local.props`, on the command line (`-p:Sts2Path=...`) or in the environment.

## Properties you can override

| Property | Default | Purpose |
|---|---|---|
| `Sts2Path` | auto-detected | game root |
| `Sts2DataDir` | `<Sts2Path>/data_sts2_<platform>` | folder holding `sts2.dll` |
| `ModsPath` | `<Sts2Path>/mods/` (macOS: inside the app bundle) | deploy target |
| `GodotPath` | platform default in `Directory.Build.props` | MegaDot executable |
| `SkipModsCopy` | `false` | `true` leaves output in `.godot/mono/temp/bin/` only |
| `PublicizeSts` | `false` | `true` makes private game members accessible at compile time via Krafs.Publicizer |
| `PckExportPreset` | `ModPack` | preset name inside `export_presets.cfg` |

Example: build into a staging folder instead of the game.

```
dotnet publish -p:ModsPath=C:/staging/mods/
```

## What goes into the `.pck`

The `ModPack` preset exports **all resources** minus an exclude list (`src/*`, `dist/*`, `docs/*`, `scripts/*`, project files, markdown). Godot only packs files it recognizes as resources, so the pack ends up with:

- `res://BoilerplateMod/localization/eng/*.json` as-is
- every PNG as an imported `.ctex` texture plus its `.import` descriptor (Godot's `ResourceLoader` resolves `res://.../file.png` to the imported texture transparently)
- `res://BoilerplateMod/mod_image.png`
- a few Godot bookkeeping files (`project.binary`, uid cache)

Inspect a pack at any time:

```
python scripts/pck-extract.py "<mods>/BoilerplateMod/BoilerplateMod.pck" --list
```

If a new folder should stay out of the pack, add a `.gdignore` file to it or extend `exclude_filter` in `export_presets.cfg`.

## Install layout the game expects

```
<mods>/
  BoilerplateMod/
    BoilerplateMod.json     required
    BoilerplateMod.dll      when has_dll is true
    BoilerplateMod.pck      when has_pck is true
    BoilerplateMod.pdb      optional
```

The loader walks `<mods>` recursively, deserializes every `.json` as a manifest, and treats the manifest's folder as the mod's payload folder. A manifest without an `id` is rejected. The Steam Workshop folder (`steamapps/workshop/content/2868840/<item>/`) is scanned the same way, which is how BaseLib arrives.

Manual install for players without the Workshop: give them the zip from `scripts/package-release.*` and tell them to extract the `mods` folder into the game root.

## Update, disable, remove

- **Update**: rebuild; files are overwritten in place. Close the game first or the copy fails with a file lock.
- **Disable**: Settings → Mod Settings, toggle it off; the loader skips disabled mods.
- **Remove**: delete `<mods>/BoilerplateMod/`. Modded saves that reference removed content will show missing models; keep a backup profile for testing.
- **Play vanilla**: launch with `-nomods` (Steam → Properties → Launch Options) or rename the `mods` folder. Modded and unmodded saves are separate.

## Version pinning

`Godot.NET.Sdk/4.5.1` in the `.csproj` `Sdk` attribute must match the game's Godot (4.5.1). `Alchyr.Sts2.BaseLib` is pinned to `3.4.10`; bump it deliberately, rebuild, and the manifest follows. After a game update re-run `dotnet build`: the compiler tells you immediately if a signature you rely on changed.

Next: [Extending the mod](05-extending.md)
