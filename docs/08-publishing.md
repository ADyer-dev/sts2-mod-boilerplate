# 8. Publishing

## Before you ship

- Bump `"version"` in the manifest (`vMAJOR.MINOR.PATCH`). Other mods may depend on yours with `min_version`, and the Workshop update note should match.
- Set `"min_game_version"` to the oldest game build you actually tested.
- Set `"affects_gameplay"` honestly: `true` if runs differ with the mod, `false` for UI, cosmetic and quality-of-life mods.
- Replace the placeholder art and `mod_image.png` (420x420).
- Build with `-c Release`, then do one clean test: delete `<mods>/<id>/`, publish, launch, play a few rooms, save and reload.

## Package

```
pwsh scripts/package-release.ps1        # windows
bash scripts/package-release.sh         # linux, macos
```

Output:

| Path | Purpose |
|---|---|
| `dist/<id>-<version>.zip` | manual install: players extract the `mods` folder into the game root |
| `dist/workshop/<id>/` | a Steam Workshop uploader workspace, described below |

The script publishes into `dist/mods/` (never into your live game folder), removes the `.pdb` unless `-IncludeSymbols` is passed, and fails if a payload the manifest declares is missing.

## Steam Workshop

Mega Crit publishes the official uploader: [github.com/megacrit/sts2-mod-uploader](https://github.com/megacrit/sts2-mod-uploader). Download a release, or build it with `dotnet build`. Prerequisites, every `workshop.json` field, the committed `workshop/` folder, timing, rules, CI limits and the release flow are in [11 Steam Workshop publishing in depth](11-workshop-publishing.md).

A workspace has four parts:

```
dist/workshop/<id>/
  content/<id>/<id>.{json,dll,pck}   what gets uploaded
  workshop.json                       title, description, visibility, changeNote, tags, dependencies, contentDescriptors
  image.png                           preview, must be under 1 MB
  README.md                           generated reminder of the commands
```

First upload:

```
ModUploader.exe upload -w "<path>/dist/workshop/<id>"
```

Steam must be running and logged in. The tool writes `mod_id.txt` into the workspace with the new Workshop item id; commit it as `workshop/mod_id.txt` next to `workshop/workshop.json` (the listing the package script copies into the workspace; `dist/` is wiped on every run). Updates use the same command with a new `-ChangeNote`; the tool reads `mod_id.txt` and updates the item.

With [sts2-dev-mcp](../../sts2-dev-mcp) the same flow is `workshop_check_prerequisites`, then `workshop_deploy` with a change note and `confirmUpload: true`; the deploy is gated by a permission prompt that names the item about to be updated.

Set `"visibility"` in `workshop.json` to `"private"` for the first upload, verify the item in the Steam client, then publish.

`workshop.json` `dependencies` must list the numeric Workshop item ids your mod requires (BaseLib is `3737335127`) so Steam offers to subscribe players to them. Manifest ids do not work there; the package script fills in the ids it knows and names the rest in the generated README.

If the upload fails, `mod-uploader.log` next to the executable has the details Mega Crit asks for in bug reports.

## Other channels

- **GitHub Releases**: attach the zip; the README in it explains the install path.
- **Nexus Mods** has a Slay the Spire 2 section; upload the same zip.

Whatever the channel, ship exactly the three files (`.json`, `.dll`, `.pck`) in a folder named after the id. Players who mix versions by copying single files get the "stale behavior" class of bugs; the zip layout prevents that.

## Maintenance after game updates

The game is in Early Access and updates can change any signature. After an update:

1. read `<game>/release_info.json` for the new version,
2. `dotnet build`; fix compile errors,
3. re-decompile every type you patch with Harmony or subclass; a patch can still bind while its meaning changed,
4. test a new run and a save from the previous version,
5. bump `min_game_version` and `version`, publish, upload with a change note.

Next: [Troubleshooting](09-troubleshooting.md)
