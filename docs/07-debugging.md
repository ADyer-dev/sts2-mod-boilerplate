# 7. Debugging

## Logs first

| Log | Location | Contents |
|---|---|---|
| Godot user log | Windows `%APPDATA%\SlayTheSpire2\logs\godot.log`; Linux `~/.local/share/SlayTheSpire2/logs/`; macOS `~/Library/Application Support/SlayTheSpire2/logs/` | everything: loader, your `Logger`, exceptions, Harmony. `godot.log` is always the live session |
| `godot<timestamp>.log` in the same folder | | previous sessions; the game rotates `godot.log` into one of these at startup, so the newest timestamped file is the run you just closed, not the current one |
| `<game>/sts2_stdout.log`, `sts2_stderr.log` | game root, only on some builds | duplicates of console output |

Search the newest file for your mod id. The loader is verbose: each manifest found, each DLL and PCK loaded, the initializer call, and `Finished mod initialization for '<name>' (<id>)`. Errors are prefixed `[ERROR]`; Harmony patch failures are logged by the loader and by BaseLib (`Applied N patches successfully, M failed`).

Write your own lines through `ModEntry.Logger`:

```csharp
ModEntry.Logger.Info("text");    // also Debug, Warn, Error
```

They appear as `[INFO] [BoilerplateMod] text`.

## In-game log window

BaseLib adds a log viewer. Settings → Mod Settings → BaseLib has *Open log window on startup* and *Open log window on error*; turn on the latter while developing so exceptions surface immediately instead of being buried in a file.

## Verbose hook tracing

Turn on *Verbose hook logging* in the mod's own settings page. The example content logs each hook invocation, which shows you the real order of `BeforeCombatStart`, `AfterPlayerTurnStart` and friends without a debugger.

## Attach a debugger

The game is a normal .NET 9 process (`SlayTheSpire2.exe`) and the build deploys the `.pdb` next to the `.dll`, so breakpoints in your code work:

- **Rider**: Run → Attach to Process → `SlayTheSpire2`. Choose the .NET Core debugger.
- **Visual Studio**: Debug → Attach to Process, code type *Managed (.NET Core, .NET 5+)*.
- **VS Code**: C# Dev Kit → `.NET: Attach to a .NET 5+ or .NET Core process`.

Build in Debug (the default). The `.pdb` uses relative paths (`PathMap`), so the IDE may ask you to locate the source folder once.

## Godot remote debugging

For engine-level output (scene tree, Godot errors) run the MegaDot editor with *Debug → Keep Debug Server Open* enabled, then launch the game with the Steam launch option:

```
--remote-debug tcp://127.0.0.1:6007
```

The game's output streams into the editor's Output panel.

## Reading the game's code

> With the [sts2-dev-mcp](https://github.com/ADyer-dev/sts2-dev-mcp) server installed, an agent can call `ref_get_type` for any type named below, `ref_search_localization` for the tables in the next section, and `ref_diff_versions` after a patch, instead of running these commands by hand.

There is no SDK or API documentation; the decompiled game **is** the documentation. Every signature in this guide was read this way.

```
dotnet tool install -g ilspycmd --version 9.1.0.7988
```

(The newest `ilspycmd` targets .NET 10; the 9.1 line runs on the .NET 9 SDK you already have.)

```
# one type to the console
ilspycmd --disable-updatecheck -t MegaCrit.Sts2.Core.Models.Relics.Anchor "<data>/sts2.dll"

# list every type, then grep
ilspycmd --disable-updatecheck -l c "<data>/sts2.dll" > types.txt

# the whole game as a project you can open and search (about a minute, ~25 MB)
ilspycmd --disable-updatecheck -p -o ./decompiled/sts2 "<data>/sts2.dll"

# same for BaseLib (workshop copy)
ilspycmd --disable-updatecheck -p -o ./decompiled/baselib "<steam>/steamapps/workshop/content/2868840/3737335127/BaseLib/BaseLib.dll"
```

Keep the decompiled output **outside** the repository: you own a licence to read it, not to redistribute it.

To keep a permanent, diffable copy that follows game patches and Steam branches, run:

```
pwsh scripts/update-decompiled.ps1
```

It decompiles the installed game and BaseLib into `../decompiled/<branch>/` as a local-only git repository with one commit and tag per version (`main-v0.111.0`, `beta-v0.112.0`, ...). After an update, `git -C ../decompiled diff main-v0.111.0 main-v0.112.0 --stat` lists exactly which game files changed. The repository has no remote; never push it.

Most productive starting points:

| Question | Type to read |
|---|---|
| how does a simple card work | `MegaCrit.Sts2.Core.Models.Cards.Backflip`, `StrikeIronclad`, `Inflame` |
| how does a relic hook combat | `MegaCrit.Sts2.Core.Models.Relics.Anchor` |
| a targeted potion | `MegaCrit.Sts2.Core.Models.Potions.SwiftPotion` |
| a power that modifies damage | `MegaCrit.Sts2.Core.Models.Powers.StrengthPower` |
| every hook you can override | `MegaCrit.Sts2.Core.Models.AbstractModel` |
| the loader itself | `MegaCrit.Sts2.Core.Modding.ModManager`, `ModManifest`, `ModHelper` |
| what commands exist | `MegaCrit.Sts2.Core.Commands.*Cmd` |

## Reading the game's assets

Localization tables, scene paths and image paths live in `SlayTheSpire2.pck`.

```
python scripts/pck-extract.py "<game>/SlayTheSpire2.pck" --list --filter "^localization/eng/"
python scripts/pck-extract.py "<game>/SlayTheSpire2.pck" --extract ./vanilla --filter "^localization/eng/(cards|relics|potions|powers|events)\.json$"
```

Copy the exact description syntax from there when writing your own strings. For images and scenes use [GDRE Tools](https://github.com/GDRETools/gdsdecomp) (*Recover Project* on the `.pck`).

## Automated restart and load check

```
pwsh scripts/launch-game.ps1 [-NoMods]                # start the game through steam, no checks
pwsh scripts/test-cycle.ps1 -Profile 3                # select profile 3, launch, verify, pass/fail
```

Both scripts refuse to run while the game is open and exit 1 without changing anything; close the game yourself first. `-Restart` (launch) and `-CloseRunningGame` (test cycle) override that for a human at the keyboard. Do not let an agent pass them: a locked dll or a running process is not proof that nobody is mid-run, and a killed game loses the current fight.

`test-cycle.ps1` edits `last_profile_id` in `%APPDATA%\SlayTheSpire2\steam\<id>\modded\profile.save` (a backup is kept), launches `steam://rungameid/2868840`, then waits for a new log and three lines: `Profile-scoped data path initialized: ...profile3`, `Finished mod initialization for '<name>' (<id>)`, and `[Startup] Time to main menu`. It exits 1 and lists any `[ERROR]` line naming the mod. The one thing it cannot do is click the consent dialog the game shows the first time the mod set changes. There is no launch argument that selects a profile or skips the menu in release builds; `nomods`, `fastmp` and `--remote-debug` are the useful ones.

## Fast iteration checklist

1. Close the game (file locks).
2. `dotnet build` for code, `dotnet publish` for assets.
3. Launch, open the newest log, search your mod id, fix the first error.
4. Test the smallest path that exercises the change: a fresh run, then a save/reload.

Restart the game between builds; there is no hot reload.

Next: [Publishing](08-publishing.md)
