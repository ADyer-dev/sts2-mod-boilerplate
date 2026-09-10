# 10. Resources

Everything this boilerplate was built from, and where to go for what it does not cover.

## Official

| Resource | What it is |
|---|---|
| [MegaDot downloads](https://megadot.megacrit.com/) | Mega Crit's Godot 4.5.1 build; required for `.pck` export |
| [sts2-mod-uploader](https://github.com/megacrit/sts2-mod-uploader) | Mega Crit's Steam Workshop upload tool |
| [Steam Workshop for Slay the Spire 2](https://steamcommunity.com/app/2868840/workshop/) | browse and publish mods |
| [v0.107.1 Major Update 2 notes](https://slaythespire.wiki.gg/wiki/Slay_the_Spire_2:V0.107.1_-_Major_Update_2) | the update that made Workshop support official (2026-06-19) |
| Slay the Spire Discord, modding channel | pinned resources and the fastest help |

## Frameworks and templates

| Resource | What it is |
|---|---|
| [BaseLib](https://github.com/Alchyr/BaseLib-StS2) and its [wiki](https://alchyr.github.io/BaseLib-Wiki/) | the framework this boilerplate depends on; Custom*Model classes, config UI, hooks, scenes, localization helpers |
| [ModTemplate-StS2](https://github.com/Alchyr/ModTemplate-StS2) and its [wiki](https://github.com/Alchyr/ModTemplate-StS2/wiki) | Alchyr's `dotnet new` templates (`Alchyr.Sts2.Templates`), including the character template; wiki pages on setup, cards, ancients, decompiling, asset extraction, shaders, replacing vanilla content |
| [Alchyr.Sts2.ModAnalyzers](https://www.nuget.org/packages/Alchyr.Sts2.ModAnalyzers) | the Roslyn analyzers wired into this project |
| [BSchneppe.StS2.PckPacker](https://www.nuget.org/packages/BSchneppe.StS2.PckPacker) | packs a `.pck` without MegaDot (PNG and JSON only); an alternative to the publish step |
| [ModSmith](https://github.com/cpimhoff/Sts2-ModSmith) | an earlier framework, now recommending BaseLib; its docs on hooks, localization and directory layout are still a clear read |

## Tutorials and examples

| Resource | What it is |
|---|---|
| [STS2 Modding Tutorial (fresh-milkshake)](https://fresh-milkshake.github.io/Modding-Tutorial/) | the most thorough vanilla-API handbook: loader internals, Harmony, assets, events, native UI, packaging |
| [STS2FirstMod (jiegec)](https://github.com/jiegec/STS2FirstMod) | minimal Godot-editor workflow for macOS and Linux |
| [TemplateMod (doctornoodlearms)](https://github.com/doctornoodlearms/TemplateMod) | the first community template; atlas-based relic art |
| [STS2 Early Access Mod Guide (Reddit)](https://www.reddit.com/r/slaythespire/comments/1rm5gvg/sts2_early_access_mod_guide/) | the original walkthrough; now points to the ModTemplate wiki |
| [Modding Tutorials on the wiki](https://slaythespire.wiki.gg/wiki/Slay_the_Spire_2:Modding_Tutorials) | community wiki hub; many pages still stubs |
| [Slay the Spire 2 modding overview (Worldeka)](https://worldeka.com/slay-the-spire-2-modding-guide-godot-4-deckbuilding-mods/) | high-level orientation |

## Tools

| Resource | What it is |
|---|---|
| [ILSpy](https://github.com/icsharpcode/ILSpy) / `ilspycmd` | decompile `sts2.dll` and `BaseLib.dll` |
| [GDRE Tools](https://github.com/GDRETools/gdsdecomp) | extract images, scenes and text from `SlayTheSpire2.pck` |
| [Harmony docs](https://harmony.pardeike.net/articles/intro.html) | patching reference |
| [Godot 4.5 docs](https://docs.godotengine.org/en/4.5/) | engine API for scenes, UI, resources |
| [STS2 Modding MCP (elliotttate)](https://github.com/elliotttate/sts2-modding-mcp) | MCP server exposing decompiled game data, code generation, build and playtest tools to Claude Code and other agents |
| [STS2 Character Mod Creator](https://slay.spencerstiles.com/) | no-code character mod generator |

## Version snapshot used for this boilerplate

| Component | Version | Date checked |
|---|---|---|
| Slay the Spire 2 | v0.111.0, commit `41cef1ea` | 2026-09-09 |
| Bundled .NET runtime | 9.0.7 (`net9.0`) | 2026-09-09 |
| Godot / MegaDot | 4.5.1 (MegaDot 4.5.1-m.14) | 2026-09-09 |
| .NET SDK | 9.0.318 | 2026-09-09 |
| BaseLib | 3.4.5 (NuGet and Workshop) | 2026-09-09 |
| Alchyr.Sts2.ModAnalyzers | 0.1.9 | 2026-09-09 |
| Alchyr.Sts2.Templates | 2.5.2 | 2026-09-09 |
| ilspycmd | 9.1.0.7988 | 2026-09-09 |
| Harmony | 2.x, shipped as `0Harmony.dll` with the game | 2026-09-09 |

Next: [Steam Workshop publishing in depth](11-workshop-publishing.md)
