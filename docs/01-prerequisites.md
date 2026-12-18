# 1. Prerequisites

Everything below was verified on **2026-12-18** against **Slay the Spire 2 v0.115.0** (Steam, Early Access). The game updates often and updates can break mods; see [Troubleshooting](09-troubleshooting.md#the-game-updated-and-my-mod-broke) when it does.

## At a glance

| Requirement | Version | Needed for | Install |
|---|---|---|---|
| Slay the Spire 2 | v0.111.0 or newer | everything; the build compiles against the game's own DLLs | Steam |
| .NET SDK | 9.x (9.0.318 tested) | `dotnet build` / `dotnet publish` | see below |
| BaseLib | 3.4.10 or newer | runtime dependency of this mod | Steam Workshop item `3737335127` |
| MegaDot | 4.5.1-m.14 | `dotnet publish` only (exports the `.pck`) | [megadot.megacrit.com](https://megadot.megacrit.com/) |
| A C# IDE | any | editing | Rider, Visual Studio 2022, or VS Code + C# Dev Kit |
| Git | any | cloning, versioning | your package manager |

Optional but strongly recommended:

| Tool | Why |
|---|---|
| `ilspycmd` 9.1.0.7988 | decompile `sts2.dll` and `BaseLib.dll` to read the real API (see [Debugging](07-debugging.md#reading-the-games-code)) |
| [GDRE Tools](https://github.com/GDRETools/gdsdecomp) | extract scenes, images and localization tables from the game's `.pck` |
| [STS2 Modding MCP](https://github.com/elliotttate/sts2-modding-mcp) | MCP server that gives Claude Code and other agents tools to query the decompiled game, build and deploy |

## What the game ships with

You do not install these; they come with the game and the build references them in place.

| File | Location (Windows) | Purpose |
|---|---|---|
| `sts2.dll` | `<game>/data_sts2_windows_x86_64/` | the game code you compile against |
| `0Harmony.dll` | same folder | Harmony 2.x, the patching library |
| `GodotSharp.dll` | same folder | Godot .NET bindings (MegaDot build) |
| `sts2.runtimeconfig.json` | same folder | declares `net9.0` and the bundled runtime `9.0.7` |
| `release_info.json` | `<game>/` | exact version and commit; check it after every update |
| `SlayTheSpire2.pck` | `<game>/` | all vanilla assets and localization (Godot PCK format v3) |

Data folder names per platform:

| Platform | Game root | Data folder | Mods folder |
|---|---|---|---|
| Windows | `C:\Program Files (x86)\Steam\steamapps\common\Slay the Spire 2` | `data_sts2_windows_x86_64` | `<game>\mods` |
| Linux | `~/.local/share/Steam/steamapps/common/Slay the Spire 2` | `data_sts2_linuxbsd_x86_64` | `<game>/mods` |
| macOS | `~/Library/Application Support/Steam/steamapps/common/Slay the Spire 2` | `SlayTheSpire2.app/Contents/Resources/data_sts2_macos_arm64` (or `_x86_64`) | `SlayTheSpire2.app/Contents/MacOS/mods` |

The build locates these automatically (`Sts2PathDiscovery.props`). Override any of them in `local.props` when Steam installed the game somewhere else.

## .NET SDK 9

The game targets `net9.0` and bundles runtime 9.0.7. Use the **SDK** (not just the runtime), major version 9. A newer SDK (10.x) can build `net9.0` projects too, but the `Godot.NET.Sdk/4.5.1` used here is tested with 9.

| Platform | Command |
|---|---|
| Windows | `winget install Microsoft.DotNet.SDK.9` |
| macOS | download the 9.0 installer from [dotnet.microsoft.com](https://dotnet.microsoft.com/download/dotnet/9.0) (choose Arm64 on Apple Silicon) |
| Linux | distro package `dotnet-sdk-9.0`, or the [dotnet-install script](https://learn.microsoft.com/dotnet/core/install/linux-scripted-manual) |

Verify:

```
dotnet --list-sdks
```

## BaseLib

[BaseLib](https://github.com/Alchyr/BaseLib-StS2) is the community framework almost every content mod depends on. It supplies the `Custom*Model` base classes, the `[Pool]` attribute that registers content, automatic id prefixing, and the in-game config UI. This boilerplate declares it as a dependency in the manifest, and the build restores the matching NuGet package `Alchyr.Sts2.BaseLib` for compilation.

Players (and you, to test) need the runtime copy:

1. Subscribe to **BaseLib** on the Steam Workshop (item id `3737335127`), or
2. download a release from GitHub and place `BaseLib.dll`, `BaseLib.pck` and `BaseLib.json` in `<mods>/BaseLib/`.

Workshop items download to `<steam>/steamapps/workshop/content/2868840/<item id>/`. The game scans that folder as well as `<game>/mods`.

## MegaDot

MegaDot is Mega Crit's build of Godot 4.5.1 with C# support. It is only used to **import assets and export the `.pck`** during `dotnet publish`; plain `dotnet build` never runs it. The game refuses packs produced by a newer Godot, so use exactly this line.

| Platform | Download | Suggested location (the build's default) |
|---|---|---|
| Windows | `megadot-4.5.1-m.14-windows-x86_64-llvm-editor-csharp.zip` (about 550 MB) from [megadot.megacrit.com/4.5.1-m.14/](https://megadot.megacrit.com/4.5.1-m.14/) | extract to `%LOCALAPPDATA%\Programs\MegaDot\` so `MegaDot_v4.5.1-stable_mono_win64.exe` sits there |
| macOS | `curl -fsSL https://megadot.megacrit.com/install.sh \| sh` | installs `~/Applications/MegaDot.app` |
| Linux | `megadot-4.5.1-m.14-linux-x86_64-editor-csharp.zip` | extract to `~/.local/share/megadot/` |

A `.sha256` file sits next to each download; verify it. If you put MegaDot anywhere else, set `GodotPath` in `local.props` (copy `local.props.example`).

Verify:

```
"<path to MegaDot executable>" --version
```

Expected output starts with `4.5.1.m.14`.

## IDE notes

- **Rider**: open `BoilerplateMod.sln`. Rider's *Build* runs `dotnet build`; use *Publish to folder* or the terminal for `dotnet publish`.
- **Visual Studio 2022**: open the `.sln`; make sure the .NET 9 SDK workload is installed.
- **VS Code**: install the *C# Dev Kit* extension; open the folder. Use the integrated terminal for `dotnet build`.

Any IDE works because the project is a normal SDK-style `.csproj`; nothing depends on Godot's editor.

## Check everything at once

```
pwsh scripts/check-env.ps1     # windows
bash scripts/check-env.sh      # linux, macos
```

The script prints one line per requirement with the detected version and path, and exits non-zero if a required item is missing.

Next: [Getting started](02-getting-started.md)
