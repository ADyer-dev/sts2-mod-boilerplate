# 2. Getting started

From a fresh clone to seeing the boilerplate content in a run. Fifteen minutes if the [prerequisites](01-prerequisites.md) are installed.

## Step 1. Clone and rename

```
git clone https://github.com/ADyer-dev/sts2-mod-boilerplate.git MyCoolMod
cd MyCoolMod
pwsh scripts/rename-mod.ps1 -NewId MyCoolMod -Author "Your Name"   # windows
bash scripts/rename-mod.sh MyCoolMod "Your Name"                    # linux, macos
```

The id must be a single PascalCase word. The script rewrites the manifest, the project and solution file names, the resource folder, the C# root namespace, and the upper-case localization prefix (`BOILERPLATEMOD-` becomes `MYCOOLMOD-`). Those five things must always agree; see [Project anatomy](03-project-anatomy.md#the-id-rule).

Skip this step if you only want to try the boilerplate as-is.

## Step 2. Verify the environment

```
pwsh scripts/check-env.ps1
```

Fix anything reported as `MISSING`. `OPTIONAL` items (MegaDot, the mods folder) are only needed from Step 4 onward.

## Step 3. Build the code

```
dotnet build
```

What happens:

1. NuGet restores `Godot.NET.Sdk`, `Alchyr.Sts2.BaseLib` and the analyzers (first run only, needs internet).
2. The manifest's BaseLib `min_version` is synced to the restored package version.
3. `src/**/*.cs` compiles against the game's `sts2.dll` and `0Harmony.dll`.
4. `MyCoolMod.dll`, `.pdb` and `MyCoolMod.json` are copied to `<game>/mods/MyCoolMod/`.

A green build with `0 Error(s)` means the game will load the code. Analyzer errors starting with `STS001` mean a localization key is missing; see [Extending](05-extending.md#localization).

## Step 4. Export the assets

```
dotnet publish
```

This repeats Step 3 and then runs MegaDot headless to import every file under `MyCoolMod/` and export `MyCoolMod.pck` into the same mods folder. Expect a wall of `savepack | Storing File:` lines and a final `[ DONE ] savepack`.

Run `dotnet publish` whenever you change images or localization. Run plain `dotnet build` for code-only changes; it is much faster.

The result in the game folder:

```
<game>/mods/MyCoolMod/
  MyCoolMod.dll
  MyCoolMod.pdb
  MyCoolMod.json
  MyCoolMod.pck
```

## Step 5. First launch

1. Make sure BaseLib is installed (Workshop subscription or `<mods>/BaseLib/`).
2. Start the game. The first time mods are detected it asks for consent to load mods, then **closes itself**. This is normal.
3. Start the game again. Modded play uses a **separate save profile** from vanilla; your unmodded saves are untouched.
4. Open **Settings → Mod Settings**. Your mod is listed with its version and the BaseLib dependency; make sure it is enabled.

To play without mods later, add `-nomods` to the Steam launch options, or rename the `mods` folder. Workshop items are still loaded unless disabled in Mod Settings.

## Step 6. See it in a run

The boilerplate adds:

| Content | Where it appears | What it does |
|---|---|---|
| **Prototype Slash** (card) | colorless pool: card rewards, shops, events | 1 energy, deal 8 damage (11 upgraded) |
| **Prototype Calibration** (card) | colorless pool | 1 energy, gain 5 Block and 2 **Calibrated** |
| **Calibrated** (power) | applied by the card above | at the start of your turn gain Block equal to its amount |
| **Prototype Compass** (relic) | shared pool: rewards, shops, chests | start each combat with 6 Block |
| **Prototype Tonic** (potion) | shared pool | draw 2 cards |
| Rest site bonus (run rule) | every rest site | heals 5 extra HP; configurable |
| Config screen | Settings → Mod Settings → Boilerplate Mod | toggles and a slider |

Start a run and check the card library, a shop, or a rest site. To find content faster, look at the **Compendium** from the main menu: modded cards and relics are listed with their source mod.

## Step 7. Read the log

Every launch writes `%APPDATA%\SlayTheSpire2\logs\godot<timestamp>.log` (Linux: `~/.local/share/SlayTheSpire2/logs/`, macOS: `~/Library/Application Support/SlayTheSpire2/logs/`). Search it for your mod id. A healthy load looks like this:

```
[INFO] Found mod manifest file ...\mods\MyCoolMod\MyCoolMod.json
[INFO] Loading assembly DLL ...\mods\MyCoolMod\MyCoolMod.dll
[INFO] Loading Godot PCK ...\mods\MyCoolMod\MyCoolMod.pck
[INFO] Calling initializer method of type MyCoolMod.ModEntry for MyCoolMod, Version=1.0.0.0, ...
[INFO] [MyCoolMod] Initializing MyCoolMod v1.0.0.0
[INFO] [MyCoolMod] MyCoolMod initialized with 1 patched method(s)
[INFO] Finished mod initialization for 'My Cool Mod' (MyCoolMod).
[INFO] [MyCoolMod] Main menu ready. Loaded mods: BaseLib, MyCoolMod
```

The last line comes from the example Harmony patch. If it is missing, see [Troubleshooting](09-troubleshooting.md).

## The daily loop

| You changed | Run | Then |
|---|---|---|
| C# code | `dotnet build` | restart the game |
| images, localization, scenes | `dotnet publish` | restart the game |
| the manifest | `dotnet build` | restart the game |

The game reads mods only at startup; there is no hot reload. Close the game before building so the copy into `mods/` is not blocked by a file lock.

Next: [Project anatomy](03-project-anatomy.md)
