# 9. Troubleshooting

Symptoms, in the order you are likely to meet them. Always read the newest log first ([where](07-debugging.md#logs-first)).

## Build

| Symptom | Cause | Fix |
|---|---|---|
| `Slay the Spire 2 not found (looked for sts2.dll in ...)` | the game is in a non-default Steam library, or not installed | copy `local.props.example` to `local.props` and set `Sts2Path` |
| `CS0246: The type or namespace name 'MegaCrit' could not be found` | game references not resolved; usually the same path problem | same as above; run `scripts/check-env.*` |
| `error STS001: Symbol must have defined localization` | a model class has no `.title`/`.description` key | add the keys with the `BOILERPLATEMOD-` prefix to the right table |
| `NU1101: Unable to find package Alchyr.Sts2.BaseLib` | no internet on first restore, or a blocked NuGet feed | restore once online; check `dotnet nuget list source` |
| `MSB3021 ... being used by another process` during copy | the game is running and holds the DLL | close the game, rebuild |
| `PublicizeCompile` errors | `PublicizeSts` is on and Krafs.Publicizer cannot process the assembly | set `PublicizeSts` to `false`, or update the Krafs.Publicizer version |
| `MegaDot not found at ...` on publish | `GodotPath` wrong | set it in `local.props`; run `"<path>" --version` to confirm |
| `MegaDot did not produce ...pck` | export preset name mismatch, corrupt `.godot/` cache, or a broken PNG | delete `.godot/` and publish again; check the MegaDot output above the error |
| publish seems to loop or prints two `Deploying` lines | the `IsInnerGodotExport` guard was removed | restore the conditions on `CopyToModsFolder` and `ExportPck` |
| Rider cannot open the solution | it created a `.slnx` | use the provided `.sln` |

## Loading

| Symptom | Cause | Fix |
|---|---|---|
| the game asked about mods and quit | first-time consent flow | start it again |
| the mod is not listed in Mod Settings | manifest missing, invalid JSON, or no `id` | validate the JSON; confirm `<mods>/<Id>/<Id>.json` exists; check the log for `Found mod manifest file` |
| `declares min game version ... higher than the current game version` | `min_game_version` is newer than the installed game | lower it, or update the game |
| `does not declare min game version. Assuming that it is supported` | field missing | add `min_game_version` |
| `depends on BaseLib ... but you have ...` or `... which cannot be found` | BaseLib missing or too old | subscribe to the Workshop item or update the manual copy |
| `Detected old-style dependencies without min version` | `dependencies` is an array of strings | use `{ "id": ..., "min_version": ... }` objects |
| `Tried to call mod initializer ... but it's not static` | `Initialize` is an instance method | make it `static` |
| `Model ... must be marked with a PoolAttribute` | a card/relic/potion class without `[Pool]` (directly or inherited) | inherit the mod's base class or add the attribute |
| `Tried to add model ... but it's too late!` | pool registration after initialization (custom code calling `ModHelper.AddModelToPool` late) | register inside `Initialize` or use BaseLib's `[Pool]` |
| `Applied N patches successfully, M failed` | a Harmony target no longer exists or changed signature | re-decompile the target and fix the patch |
| the mod loads twice or ids collide | a manual copy in `mods/` plus a Workshop copy | delete one |

## In game

| Symptom | Cause | Fix |
|---|---|---|
| card shows `cards.BOILERPLATEMOD-...title` or a raw key | localization not in the `.pck` (only `dotnet build` was run), or key prefix mismatch | `dotnet publish`; check the key equals `Id.Entry` (root namespace upper-cased + `-` + slug) |
| `Missing sprite ... card_atlas` or `Missing image ... using placeholder` warnings | art stem mismatch or stale `.pck` | file stem must equal the id without prefix, lower-case; `dotnet publish` |
| art still old after publish | Godot's import cache kept the old texture | delete `.godot/imported/` and publish |
| content never appears in rewards | wrong pool, `IsAllowed` false, or rarity `None` | check `[Pool]`, rarity, and `IsAllowed`; use the Compendium to confirm the model exists |
| config values do not save | properties are not `public static` | make them public static get/set |
| co-op partner sees a mismatch warning | `affects_gameplay` differs from reality, or versions differ | both players use the same version; set `affects_gameplay` correctly |
| a save fails to load after renaming a class | the save stores model ids | keep ids stable once released; use `[CustomID("OLD_NAME")]` from BaseLib to keep an old id after a rename |

## The game updated and my mod broke

1. Read `<game>/release_info.json`; note the new version.
2. `dotnet build`. Compile errors point at renamed or removed members.
3. Re-decompile every game type you patch or subclass and compare with the previous version.
4. Update `Godot.NET.Sdk` in the `.csproj` only if the game moved to a new Godot line (check `SlayTheSpire2.pck` with `scripts/pck-extract.py`, the header prints the Godot version).
5. Update `Alchyr.Sts2.BaseLib` if BaseLib released a compatibility version.
6. Test a new run and an old save; publish with a bumped `version` and `min_game_version`.

## Reset everything

```
rm -rf .godot dist
dotnet build
dotnet publish
```

Deleting `.godot/` removes the import cache and the .NET build output; nothing in it is source.

Next: [Resources](10-resources.md)
