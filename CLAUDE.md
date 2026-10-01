# CLAUDE.md

Instructions for Claude Code and other coding agents working in this repository. Humans: the guide in `docs/` is written for you; this file is the condensed version an agent needs.

## What this is

A Slay the Spire 2 mod (C#, .NET 9, Godot 4.5.1 via MegaDot, BaseLib framework). The game loads `<id>.dll` and `<id>.pck` from its `mods` folder using `<id>.json` as the manifest. `docs/03-project-anatomy.md` explains every file.

## Commands

| Task | Command |
|---|---|
| verify toolchain | `pwsh scripts/check-env.ps1` or `bash scripts/check-env.sh` |
| compile and deploy code | `dotnet build` (copies `.dll/.pdb/.json` into the game's mods folder) |
| compile, deploy, export assets | `dotnet publish` (also runs MegaDot to build the `.pck`; needed after any change under `BoilerplateMod/`) |
| build without touching the game | `dotnet build -p:SkipModsCopy=true` |
| release artifacts | `pwsh scripts/package-release.ps1` |
| publish to the Steam Workshop | sts2-dev-mcp `workshop_check_prerequisites` then `workshop_deploy` (confirm in the prompt); by hand: `ModUploader.exe upload -w dist/workshop/<id>`. Listing and item id live in `workshop/` |
| test co-op alone (host + 1-3 clients on this PC, Steam skipped, isolated saves) | `pwsh scripts/mp-test.ps1 [-Clients 1-3] [-ModPath <mod folder>] [-Prepare]`; see `docs/11-workshop-publishing.md` "Testing co-op alone" |
| inspect a pack | `python scripts/pck-extract.py <file.pck> --list` |
| read game code | `ilspycmd --disable-updatecheck -t <FullTypeName> "<game>/data_sts2_windows_x86_64/sts2.dll"` |

Close the game before building; the deploy step fails on locked files. There is no hot reload; restart the game to test.

Once the mod is on the Workshop, the subscribed copy competes with the local build: the game keeps whichever copy of an id has the higher manifest version and, on a tie, the local one, and it silently disables the other. Keep the manifest `version` at or above the published item while developing, and test with `scripts/test-cycle.ps1`: it refuses to launch when the Workshop copy would win and reports which copy the game kept (`workshop copy`, `copy loaded`, `mod enabled` rows).

## Invariants (do not break)

1. **The id rule.** Manifest `id`, file names, resource folder, `AssemblyName`, and the C# root namespace are all the same PascalCase word. Rename only with `scripts/rename-mod.*`.
2. **Model ids are prefixed.** BaseLib turns class `FooBar` in namespace `BoilerplateMod.*` into id `BOILERPLATEMOD-FOO_BAR`. Localization keys use that full id; art file stems use the lower-cased part after the dash (`foo_bar`).
3. **Every content class gets localization.** The analyzer fails the build (`STS001`) without `.title`/`.description` keys in the matching table under `BoilerplateMod/localization/eng/`.
4. **Cards, relics and potions need a pool.** Inherit `BoilerplateCard` / `BoilerplateRelic` / `BoilerplatePotion` (they carry `[Pool]`), or add `[Pool(typeof(...))]` yourself. Powers and singletons need none.
5. **Use commands, not field mutation.** Gameplay changes go through `*Cmd` classes (`DamageCmd`, `CreatureCmd`, `PowerCmd`, `CardPileCmd`, `PlayerCmd`, `RelicCmd`) and are awaited.
6. **Harmony last.** Prefer a model override, then an `AbstractModel` hook, then a narrow `Postfix`. Never `.Wait()`/`.Result` on game tasks.
7. **Do not commit `.godot/`, `dist/`, `local.props`, or `*.import` files.**

## Adding content, step by step

1. Create `src/Content/<Kind>/<Name>.cs` inheriting the mod base class for that kind. Copy the nearest example in the same folder; it is verified against the current game.
2. Add `BOILERPLATEMOD-<NAME_SLUG>.title` and `.description` (plus `.flavor` for relics, `.smartDescription` for powers) to `BoilerplateMod/localization/eng/<kind>.json`. Use vanilla syntax: `{Damage:diff()}` on cards, `[blue]{Block}[/blue]` on relics and potions, `[gold]Keyword[/gold]` for keywords.
3. Add art at the sizes in `docs/05-extending.md#assets` with the stem `<name_slug>` lower-cased, or rely on the placeholder fallback for now.
4. `dotnet publish`, launch, search the newest `%APPDATA%\SlayTheSpire2\logs\godot*.log` for the mod id, then test in a run.

Recipes for every kind, including events, run rules, config options, patches and characters: `docs/05-extending.md`. Signatures, enums, pools, variables and all 182 hooks: `docs/06-api-cheatsheet.md`.

## When something is unknown

The game has no public API documentation. Decompile before guessing:

```
ilspycmd --disable-updatecheck -t MegaCrit.Sts2.Core.Models.Cards.Backflip "<game>/data_sts2_windows_x86_64/sts2.dll"
ilspycmd --disable-updatecheck -l c "<game>/data_sts2_windows_x86_64/sts2.dll" | grep <Keyword>
```

BaseLib lives at `<steam>/steamapps/workshop/content/2868840/3737335127/BaseLib/BaseLib.dll` and decompiles the same way. Vanilla localization tables come out of `SlayTheSpire2.pck` with `scripts/pck-extract.py`. Treat everything decompiled as read-only reference; never copy game assets or code into the repository.

## Code style

- XML doc comment (`/// <summary>`) on every class, constant, public member and any non-obvious override; state intent, requirements and error behavior, and justify unusual choices.
- Inline comments are rare, lowercase and short.
- File-scoped namespaces, primary constructors where the base class takes arguments, `sealed` on concrete content classes, nullable enabled.
- Names: content classes are nouns (`FrostLance`), patches end in `Patch`, rules end in `Rule`, base classes are `Boilerplate<Kind>` until renamed.

## Verification before claiming done

- `dotnet build` shows `0 Error(s)`; new analyzer warnings are addressed.
- After asset changes, `dotnet publish` ends with `[ DONE ] savepack` and `scripts/pck-extract.py --list` shows the new files under `BoilerplateMod/`.
- The game log shows `Finished mod initialization for '<name>' (<id>)` and no `[ERROR]` lines mentioning the mod.
