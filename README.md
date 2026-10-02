# Slay the Spire 2 mod boilerplate

A complete, building, loadable starting point for **Slay the Spire 2** mods, with a guide that explains every moving part. Clone it, rename it, run two commands, and your mod is in the game.

Verified on **Slay the Spire 2 v0.111.0** with **.NET SDK 9** and **MegaDot 4.5.1-m.14**: BaseLib 3.4.5 on 2026-09-09, BaseLib 3.4.7 on 2026-09-14. The manifest asks for BaseLib 3.4.5 or newer.

## What you get

| Piece | Purpose |
|---|---|
| `dotnet build` / `dotnet publish` pipeline | compiles against the installed game, deploys into the mods folder, exports the `.pck` with MegaDot; no Godot editor session needed |
| Two example cards, a power, a relic, a potion | one working, documented example of each content type, using the vanilla command API |
| A run rule and a config screen | hook-only singleton plus a Mod Settings page with a toggle and a slider |
| A Harmony patch | the minimal, safe shape of a patch |
| Placeholder art at the right sizes | the build works before you draw anything |
| Scripts | `check-env`, `rename-mod`, `package-release` (PowerShell and bash; release zip plus the ModUploader workspace, listing taken from `workshop/`), `pck-extract.py`, `update-decompiled.ps1` (local diffable decompile of each game version), `launch-game.ps1` and `test-cycle.ps1` (launch into a profile and verify the load from the log; they never close a running game) |
| `workshop/` | the Steam Workshop listing template (`workshop.json`); the item id joins it as `mod_id.txt` after the first upload, so a release never depends on anything under `dist/` |
| `.github/workflows/validate.yml` | hosted check of the manifest, localization tables and id consistency on every push |
| The guide in `docs/` | prerequisites, step-by-step setup, anatomy, build internals, extension recipes, an API cheat sheet with all 182 hooks, debugging, publishing, Workshop publishing in depth, troubleshooting |
| `CLAUDE.md` | instructions so Claude Code and other coding agents can extend the mod correctly |

## Quick start

Prerequisites: the game, .NET SDK 9, BaseLib from the Steam Workshop (item `3737335127`), and MegaDot for asset export. Details in [docs/01-prerequisites.md](docs/01-prerequisites.md).

```bash
git clone https://github.com/ADyer-dev/sts2-mod-boilerplate.git MyCoolMod
cd MyCoolMod
pwsh scripts/rename-mod.ps1 -NewId MyCoolMod -Author "You"   # or: bash scripts/rename-mod.sh MyCoolMod "You"
pwsh scripts/check-env.ps1                                     # or: bash scripts/check-env.sh
dotnet build      # code  -> <game>/mods/MyCoolMod/
dotnet publish    # code + assets (.pck)
```

Launch the game, accept mod loading (it restarts once), open **Settings → Mod Settings**, start a run. Full walkthrough: [docs/02-getting-started.md](docs/02-getting-started.md).

## The guide

| Chapter | Read it when |
|---|---|
| [01 Prerequisites](docs/01-prerequisites.md) | setting up a machine |
| [02 Getting started](docs/02-getting-started.md) | first build to first run |
| [03 Project anatomy](docs/03-project-anatomy.md) | you want to know what each file does and the id rule |
| [04 Build, publish, install](docs/04-build-publish-install.md) | build internals, overrides, what is in the `.pck` |
| [05 Extending](docs/05-extending.md) | adding cards, powers, relics, potions, events, rules, config, patches, localization, assets, characters |
| [06 API cheat sheet](docs/06-api-cheatsheet.md) | namespaces, base classes, commands, variables, enums, pools, every hook |
| [07 Debugging](docs/07-debugging.md) | logs, debugger, decompiling, reading the game's assets |
| [08 Publishing](docs/08-publishing.md) | packaging, Steam Workshop, maintenance after game updates |
| [09 Troubleshooting](docs/09-troubleshooting.md) | something is red |
| [10 Resources](docs/10-resources.md) | links and the version snapshot |
| [11 Workshop publishing in depth](docs/11-workshop-publishing.md) | prerequisites, uploader behavior, the committed `workshop/` listing, rules, repo layout, CI/CD limits, release flow, testing checklist |
| [Friction log](docs/friction-log.md) | every pain point met so far, with what should exist to prevent it; contribute yours |

Working with an agent? The sibling repo [sts2-dev-mcp](https://github.com/ADyer-dev/sts2-dev-mcp) is an MCP server that exposes this repo's scripts and the decompiled reference as tools (paths, prerequisites, `ref_get_type`, localization search, version diffs across the live and beta branches, a vanilla compendium of cards, relics, monsters and rules, a friction log, and Workshop packaging and upload). Install it once with its `scripts/install.ps1`.

## Design choices

- **BaseLib dependency.** The community framework handles content registration, id prefixing, config UI and dozens of compatibility patches. Building on it is what every current template does; the guide still explains the vanilla loader underneath.
- **Plain SDK-style `.csproj`.** Any IDE, any OS. Godot's editor is never opened; MegaDot is driven headless by `dotnet publish`.
- **Everything verified.** Signatures come from decompiling the installed game and BaseLib, localization syntax from the game's own tables, paths from a real build and export.
- **Self-documenting code.** Every class, constant and non-obvious member carries a concise XML doc comment; inline comments are rare.

## Repository layout

```
BoilerplateMod.csproj / .sln / .json     project, solution, mod manifest
Directory.Build.props, Sts2PathDiscovery.props, local.props.example
project.godot, export_presets.cfg        headless export configuration
BoilerplateMod/                          packed resources: images/, localization/, mod_image.png
src/                                     C#: ModEntry, ModConfig, Resources/, Content/, Patches/
scripts/                                 check-env, rename-mod, package-release, pck-extract, update-decompiled, launch-game, test-cycle, mp-test
workshop/                                Steam Workshop listing (workshop.json; mod_id.txt after the first upload)
docs/                                    the guide
.github/workflows/validate.yml           hosted validation on push
```

## Credits

Built on the work of the Slay the Spire 2 modding community: [Alchyr's BaseLib and ModTemplate](https://github.com/Alchyr/ModTemplate-StS2), the [fresh-milkshake modding tutorial](https://fresh-milkshake.github.io/Modding-Tutorial/), [ModSmith](https://github.com/cpimhoff/Sts2-ModSmith), [STS2FirstMod](https://github.com/jiegec/STS2FirstMod), doctornoodlearms' original guide, and Mega Crit for the built-in loader, MegaDot and the Workshop uploader. Path discovery is adapted from Alchyr's template (MIT).

## License

MIT. Slay the Spire 2 and its assets belong to Mega Crit; nothing from the game is redistributed here.
