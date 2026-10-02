# 11. Steam Workshop publishing in depth

Extends [Publishing](08-publishing.md) and [`scripts/package-release.ps1`](../scripts/package-release.ps1), which already produce `dist/<id>-<version>.zip` and a ModUploader workspace at `dist/workshop/<id>/`. This file does not repeat that packaging step; it covers everything around it: prerequisites, the uploader's exact behavior, the publish/update flow, ship-with-your-mod documentation, repo layout, CI/CD, testing, and version etiquette. Every claim below is cited; anything Mega Crit or Valve doesn't document is marked **not documented**.

## 1. Prerequisites

| Requirement | Detail | Source |
|---|---|---|
| Own Slay the Spire 2 | app id `2868840`; Steamworks API calls are scoped to this id via a bundled `steam_appid.txt` | [`ModUploader.csproj`](https://github.com/megacrit/sts2-mod-uploader/blob/main/ModUploader.csproj), [`UploadCommand.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/UploadCommand.cs) |
| Steam client running and logged in | `SteamAPI.InitEx` connects to a local, already-authenticated client; there is no headless login path (see §5) | [`Program.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/Program.cs) |
| Non-"limited" Steam account | Steam gates Workshop submission on accounts that have spent ≥$5; **documented for Dota 2's Workshop specifically**, not confirmed for STS2 — treat as the general Steam limitation | [Dota 2 Workshop account prep](https://help.steampowered.com/en/faqs/view/0CCF-571A-4430-0130) |
| Steam Guard | Not documented as a hard Workshop gate by Mega Crit or Valve; Valve recommends it account-wide | not documented |
| Workshop legal agreement accepted | Required before an item can go public; the uploader logs the link but does not auto-accept it — open it in a browser once | [`UploadCommand.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/UploadCommand.cs) (`https://steamcommunity.com/sharedfiles/workshoplegalagreement`), [canonical URL](https://steamcommunity.com/workshop/workshoplegalagreement/) |

### Obtaining ModUploader

- **Release (recommended):** [Releases page](https://github.com/megacrit/sts2-mod-uploader/releases) — self-contained, trimmed single-file zips per platform (`win-x64`, `win-arm64`, `linux-x64`, `osx-x64`, `osx-arm64`), built by the repo's own [`release.yml`](https://github.com/megacrit/sts2-mod-uploader/blob/main/.github/workflows/release.yml). Latest at research time: `v0.2.0` (2026-06-26).
- **From source:** clone the repo and `dotnet build` (or `dotnet publish -r <rid>`). Requires the **.NET 9 SDK** (`global.json` pins `9.0.0`, `rollForward: latestMinor`); the project itself targets `net8.0`. Steamworks.NET is vendored as a local NuGet package under `steam/`, so no separate Steamworks SDK download is needed. [`global.json`](https://github.com/megacrit/sts2-mod-uploader/blob/main/global.json), [`ModUploader.csproj`](https://github.com/megacrit/sts2-mod-uploader/blob/main/ModUploader.csproj), [`nuget.config`](https://github.com/megacrit/sts2-mod-uploader/blob/main/nuget.config)

### `workshop.json` fields (from `ModConfig.cs` and the template README)

| Field | Type | Meaning |
|---|---|---|
| `title` | string | Workshop item title |
| `description` | string | Workshop item description (BBCode-like Steam formatting) |
| `visibility` | string | `private`, `public`, `unlisted`, or `friends_only` (`friends`/`friendsonly` also accepted); invalid values fail the upload |
| `changeNote` | string | Shown in the item's update history; empty string if omitted |
| `tags` | string[] | Freeform; the tag **"Tools & APIs" is reserved** for mods that function as tools/APIs |
| `dependencies` | ulong[] | **Steam Workshop item IDs** (numeric), not titles — Steam's "Required Items" list, offered for auto-subscribe. If the key is `null`/omitted, existing Required Items are left untouched; if present, it fully reconciles (adds and removes) against Steam's current list |
| `contentDescriptors` | string[] | `nudity`, `frequent_violence`, `adult_only`, `gratuitous_nudity`, `general_mature` — anything else fails the upload |
| `minBranch` / `maxBranch` | string | Steam beta-branch gating (e.g. `public-beta`/`public`). The template's own comment says these "seem to have weird behavior" — prefer setting required versions on the Workshop web page instead |

The package scripts map known manifest ids to Workshop ids (BaseLib → `3737335127`) and list any they cannot map in the generated `dist/workshop/<id>/README.md` for you to fill in by hand. [`ModConfig.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/ModConfig.cs), [`template/README.md`](https://github.com/megacrit/sts2-mod-uploader/blob/main/template/README.md)

Don't confuse this with the mod **manifest's** own `dependencies` (`{id, min_version}` objects, keyed by manifest id) — that's the in-game loader's dependency check, unrelated to Steam's Required Items. See §7.

### Other workspace parts

| Item | Rule | Source |
|---|---|---|
| `image.png` | Required, must be **< 1 MB** | uploader validates this before any Steam call — [`UploadCommand.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/UploadCommand.cs) |
| `previews/` (optional) | Additional images beyond `image.png`, each < 1 MB, matched to existing Steam previews **by filename**; a file removed locally is removed from the item; omit the folder entirely to leave existing previews untouched | same |
| `mod_id.txt` | Written automatically after the first successful upload; deleting it makes the next `upload` create a brand-new item instead of updating. Commit it as `workshop/mod_id.txt` in the repo (below) so it survives the next package run | same |
| `mod-uploader.log` | Written next to the executable on every run; attach it when reporting bugs to Mega Crit | [README](https://github.com/megacrit/sts2-mod-uploader/blob/main/README.md) |

Commands: `ModUploader.exe new -w <dir>` (scaffold), `ModUploader.exe upload -w <dir> [-i <id>]` (create or update — `-i` overrides `mod_id.txt`), `ModUploader.exe remove -w <dir> [-i <id>]` (unpublish from Steam; the local workspace is untouched). [`Program.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/Program.cs), [`RemoveCommand.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/RemoveCommand.cs)

### The committed `workshop/` folder

`dist/` is wiped on every package run, so the listing lives in the repo and is copied into the workspace:

| File | Content |
|---|---|
| `workshop/workshop.json` | the listing: `title`, `description` (Steam BBCode), `visibility`, `tags`, `dependencies` (numeric item ids), `contentDescriptors`, optional `minBranch`/`maxBranch`. Every key present overrides the manifest-derived default; `changeNote` is normally passed per release instead (`-ChangeNote`). The boilerplate ships a template that `rename-mod.*` retitles |
| `workshop/mod_id.txt` | the published item id, one number. Absent until the first upload; copy it out of the workspace afterwards (`workshop_deploy` does this for you) |

Without the folder `package-release.*` falls back to the manifest name and description, maps BaseLib to its item id, and leaves the item `private`.

## 2. Step-by-step: first publish and updates

### With sts2-dev-mcp

The [sts2-dev-mcp](../../sts2-dev-mcp) server wraps the whole flow in three tools an agent can call: `workshop_check_prerequisites` (validates `workshop/workshop.json` against what the uploader accepts, the preview image size, ModUploader, and whether Steam is running and logged in), `workshop_package` (this repo's `package-release.ps1` with `-RepoRoot`), and `workshop_deploy` (check, package, `ModUploader upload`, then writes a new item id back to `workshop/mod_id.txt`). The deploy refuses without `confirmUpload: true`, and the server's `workshop-guard.js` hook additionally requires a passing check from the last 30 minutes and asks the owner to approve the exact item and change note in the permission prompt. `dryRun: true` rehearses everything but the upload. The manual steps below are what those tools do.

### By hand

| # | Step | Typical time | Notes |
|---|---|---|---|
| 1 | Run `pwsh scripts/package-release.ps1 -ChangeNote "..."` | seconds | produces `dist/workshop/<id>/` from the committed `workshop/` folder |
| 2 | Edit `workshop/workshop.json` in the repo (not the generated copy): title, description, `tags`, `dependencies` (Workshop IDs), `contentDescriptors`; leave `visibility: "private"`; rerun step 1 | a few minutes | boilerplate defaults `visibility` to `private` already |
| 3 | Replace `image.png` (< 1 MB); add `previews/` if desired | minutes | |
| 4 | Ensure Steam is running and logged in | — | one-time per session |
| 5 | `ModUploader.exe upload -w dist/workshop/<id>` | upload time scales with content size — BaseLib is 1.22 MB, MintySpire2 is 0.61 MB, so a typical code+art mod uploads in **well under a minute** on a normal connection | writes `mod_id.txt`; opens the item's Steam overlay page on success |
| 6 | Verify the item in the Steam client (title, image, description render correctly) | minutes | |
| 7 | Accept the Workshop legal agreement in-browser if not already done | one-time | the tool only prints the link, does not accept it for you |
| 8 | Flip `visibility` to `public` in `workshop/workshop.json`, rerun steps 1 and 5 | seconds + propagation | **appearance/propagation time is not documented by Mega Crit**; Steam UGC uploads have no publicly-documented manual review queue for this game — the item becomes visible per its visibility setting once `SubmitItemUpdate` returns success |
| 9 | Copy `mod_id.txt` from the workspace to `workshop/mod_id.txt` and commit it (`dist/` is wiped by the next package run) | — | `workshop_deploy` does this automatically |

**Updates:** rerun step 1 with a new `-ChangeNote`, then step 5 — `mod_id.txt` makes it an update automatically.

### Workshop rules and content policy

| Topic | What's known | Source |
|---|---|---|
| Legal agreement | Governs Workshop Contributions; Valve is not obligated to host/distribute content and may remove it for any reason | [Workshop Legal Agreement](https://steamcommunity.com/workshop/workshoplegalagreement/), summarized in search results — **full text requires visiting the page directly; a generic content summary could not be extracted here** |
| Subscriber Agreement | Umbrella terms for all Steam content | [Steam Subscriber Agreement](https://store.steampowered.com/subscriber_agreement/) |
| Copyright | No official STS2-specific text found; general Steam Workshop practice (and this boilerplate's own README) is: **never redistribute decompiled game code or ripped assets** — ship only your own art/text/compiled code | [`README.md`](../README.md) ("nothing from the game is redistributed"), [`CLAUDE.md`](../CLAUDE.md) ("treat everything decompiled as read-only reference") |
| Mature content | Tag via `contentDescriptors`; up to 5 values are recognized by the client (`nudity`, `frequent_violence`, `adult_only`, `gratuitous_nudity`, `general_mature`) | [`UploadCommand.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/UploadCommand.cs) |
| Removal grounds | Not documented for STS2 specifically; general Steam community reports cite undisclosed nudity/sexual content, malware, and impersonation as common removal reasons | [community discussion](https://steamcommunity.com/discussions/forum/7/4333105935809887427/) (not an official Valve source — treat as anecdotal) |

## 3. Documentation to ship

### Workshop description template

```
[Mod Name]

[One-line pitch]

Features
- ...

Compatibility
- Game version: v0.x.x+ (min_game_version in the manifest)
- BaseLib: vX.Y.Z+
- Multiplayer: [co-op notes — does the host or both players need it?]
- Known conflicts: [...]

Settings
- [Mod Settings entries, if any]

Known issues
- ...

Source & changelog: https://github.com/<you>/<repo>
Dependencies: [linked Workshop items, if any]
```
This mirrors what BaseLib and MintySpire2 actually publish (§8) — short feature lists, a GitHub link, and (for MintySpire2) explicit credits.

### Repo docs

| File | Content | Notes |
|---|---|---|
| `README.md` | pitch, install (manual zip + Workshop link), quick start, credits | boilerplate's own `README.md` is a working example |
| `CHANGELOG.md` | one section per version, `## vX.Y.Z - YYYY-MM-DD`, grouped `Added`/`Changed`/`Fixed` | not currently in the boilerplate; [Keep a Changelog](https://keepachangelog.com/) is a common convention — **format choice, not a Mega Crit requirement** |
| `LICENSE` | MIT is what this boilerplate uses (`Copyright (c) 2026 Herz`) — permissive, compatible with BaseLib being MIT-adjacent tooling; credit BaseLib and any borrowed code (see boilerplate `README.md` Credits section) in your own README regardless of license choice | [`LICENSE`](../LICENSE) |

## 4. GitHub repository structure and workflow

| Practice | Recommendation | Why |
|---|---|---|
| Branches | `main` always buildable; feature branches per change | standard |
| Tags | `vX.Y.Z` matching the manifest's `version` field exactly | the manifest already uses this format (`BoilerplateMod.json`: `"version": "v0.1.0"`) so a tag push can trigger packaging without re-deriving the version |
| Releases | Attach `dist/<id>-<version>.zip` to a GitHub Release per tag | matches `08-publishing.md`'s "GitHub Releases: attach the zip" |
| Exclusions | Never commit `.godot/`, `dist/`, `local.props`, `*.import`, or anything decompiled from the game/BaseLib | `CLAUDE.md` invariant 7 |
| Visibility | Public repos are normal for STS2 mods (BaseLib and MintySpire2 both link public GitHub repos from their Workshop pages); private is fine pre-release | observed on both sampled Workshop pages |

## 5. CI/CD

### What GitHub-hosted runners can and cannot do

| Can run without the game | Cannot run without the game |
|---|---|
| JSON schema/shape validation (manifest keys, dependency object shape, id-prefix checks on localization keys) — this boilerplate already has [`.github/workflows/validate.yml`](../.github/workflows/validate.yml) doing exactly this | `dotnet build`/`publish` — needs `sts2.dll` from a licensed, installed game copy for compile-time references |
| C#/JSON formatting checks | MegaDot `.pck` export — needs the MegaDot Godot build and the project's own resources |
| Static analysis that doesn't need the game assembly | `ModUploader.exe upload` — needs a running, logged-in Steam client (see below) |

`validate.yml`'s own header comment already states this design: *"static checks that need neither the game nor megadot: manifest shape, localization json, id consistency. a full compile requires sts2.dll from a licensed game install, so it is intentionally not done here."* [`validate.yml`](../.github/workflows/validate.yml)

### Can ModUploader run unattended in CI?

**Not in the way SteamCMD's builder can.** `Program.InitializeSteam()` calls `SteamAPI.InitEx`, which attaches to a Steam client process already running and authenticated on the same machine via local IPC — there is no username/password/anonymous-login flag comparable to `steamcmd +login`. [`Program.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/Program.cs)

Practical implication for a **self-hosted runner on the modder's own machine** (which already has the game and can compile):
- It *can* be scripted (no console prompts in the upload path itself) **if** Steam is already running, already logged in, Steam Guard is already satisfied for that session, and — for a brand-new item — the legal agreement was accepted once beforehand in a browser.
- It *cannot* recover from a Steam Guard prompt or a logged-out client unattended; a stalled `SteamAPI.InitEx` or an expired session will hang or fail the job with no interactive fallback. Treat the Workshop upload step as **semi-automated at best**: safe to script, but the runner's Steam session needs to be kept alive and authenticated out-of-band.

### Release flow

Because the compile, the `.pck` export and the upload all need the modder's own machine, the release flow runs there, from the agent session, with `validate.yml` as the only hosted step:

1. Bump `version` in the manifest, merge to `main`, tag `vX.Y.Z` (GitHub Releases with the zip attached are optional and manual).
2. `workshop_check_prerequisites` on the repo; fix anything red.
3. `workshop_deploy` with the change note and `confirmUpload: true`; approve the permission prompt. A dry run first is cheap.
4. First publish only: accept the legal agreement (the result flags it), verify the item in Steam, then flip `visibility` in `workshop/workshop.json` and deploy again.

A tag-triggered GitHub Actions pipeline with a self-hosted runner was evaluated and dropped: it would have needed a permanently logged-in Steam session on the runner, could not recover from a Steam Guard prompt, and gained nothing over a local tool call that already has the game, MegaDot and Steam at hand. The constraints above still apply to any future automation.

## 6. Testing before release

| Check | How | Fits with |
|---|---|---|
| Fresh install of the packaged zip | delete `<game>/mods/<id>/`, extract the zip, launch | `08-publishing.md` "Before you ship" |
| Clean profile | new save profile, verify no crash on menu/run start | `scripts/test-cycle.ps1 -Profile <1-3>` selects a profile and watches the log for mod init + main menu, pass/fail table | [`test-cycle.ps1`](../scripts/test-cycle.ps1) |
| Local build vs the subscribed copy | once the item is published and you subscribe to it, the game sees two copies of the same id. `ModManager.RemoveDisabledMods` keeps the one with the higher manifest version, the local one on a tie, and disables the other; a local build older than the published item never runs. Keep the manifest `version` at or above the published one while developing | `test-cycle.ps1` refuses to launch when the Workshop copy would win (`workshop copy` row) and reads the loader's warning afterwards (`copy loaded` row); never edit Steam's workshop folder to work around it | [`test-cycle.ps1`](../scripts/test-cycle.ps1) |
| Co-op, partner has the mod | verify sync/behavior in a shared run | `scripts/mp-test.ps1` runs a host and 1-3 clients on one PC, no second player needed; see "Testing co-op alone" below | [`mp-test.ps1`](../scripts/mp-test.ps1) |
| Co-op, partner does not have the mod | verify the game's own compatibility handling degrades gracefully (or blocks joining, per game behavior) | manual; **exact host/client requirement for STS2 co-op mods is not documented in this repo** | — |
| Save/reload | start a run, save, quit, reload, confirm mod state persists | manual | — |
| Game update compatibility | after any STS2 patch, re-run the "Maintenance after game updates" steps in `08-publishing.md` (read `release_info.json`, rebuild, re-decompile patched types, retest a new run and a carried-over save) | `08-publishing.md` §"Maintenance after game updates" | — |

`test-cycle.ps1` covers the "does it load and reach the main menu without [ERROR] lines" portion of this list automatically, and `mp-test.ps1` sets up the co-op session; the rest (save/reload, gameplay correctness, what a co-op session should show) is manual playtesting.

### Testing co-op alone

`scripts/mp-test.ps1` starts one host and 1-3 client windows of the game on the same PC, linked over localhost, so a co-op mod can be tested without a second player.

```
pwsh scripts/mp-test.ps1                    # host + 1 client
pwsh scripts/mp-test.ps1 -Clients 2 -ModPath C:\src\MyMod\dist\MyMod
pwsh scripts/mp-test.ps1 -Prepare           # build the mirror and install mods, launch nothing
```

How it works:

- **Dev switches.** `--fastmp host_standard` makes the host listen on ENet `127.0.0.1:33771`; `--fastmp join --clientId 1000` makes a client connect to it with no Steam lobby. `--force-steam off` skips Steam initialization so the null platform is used. The host is player id 1, clients are 1000, 2000, 3000.
- **Save isolation.** Without Steam each copy saves under `%APPDATA%\SlayTheSpire2\default\<id>\`, never under the `steam\<steamId>\` profiles you play on. Every copy also logs to its own file in `%LOCALAPPDATA%\sts2-mp-test\logs\`, so the play game's `godot.log` is untouched.
- **Mirror.** The copies run from `%LOCALAPPDATA%\sts2-mp-test\game`, a hardlinked mirror of the install (no extra disk space) with its own `mods` folder. The Steam install and its `mods` folder are only read. The mirror is rebuilt after a game patch. If the Steam library is on a different volume than `%LOCALAPPDATA%`, hardlinks fail and the script copies the files instead (about 3 GB).
- **Mods.** Without Steam the game ignores Workshop subscriptions, so the script copies BaseLib (`-WorkshopId`, default `3737335127`) and every `-ModPath` folder into the mirror. Alternatively deploy a build straight into it with `dotnet build -p:ModsPath="%LOCALAPPDATA%\sts2-mp-test\game\mods\"`; run `-Prepare` first if the mirror does not exist yet.
- **Mod consent.** Each copy (host and every client id) skips all mods until it has accepted the mod warning once. The script names the copies that need it: open Mods on their main menu, accept, close every test window, and run the script again.
- **Result.** The script starts the clients only once the host is listening on UDP 33771, up to 90 s. Then it waits for mod initialization and prints one row per copy: loaded mods, mods skipped for missing consent, and the `[ERROR]` count. Exit codes:
  - 0: all copies are clean.
  - 1: an earlier test copy is still running, or another process holds port 33771.
  - 2: the host never listened, or a copy needs attention.

Limits:

- Steam lobbies, invites, Steam ids and any code that branches on `PlatformType.Steam` are not exercised; testing those still needs a real second player.
- `fastmp`, `--force-steam` and `-wpos` are developer switches found in the decompiled code, not a supported API. After a game patch re-check `NMainMenu.CheckCommandLineArgs` and `NJoinFriendScreen.FastMpJoin`.
- The script never inspects or closes the play game. Close the test windows yourself.

## 7. Version compatibility etiquette

| Field | Where | Meaning |
|---|---|---|
| `min_game_version` | mod manifest | oldest STS2 build you actually tested; bump it, don't just leave it stale, since the game is Early Access and "updates can change any signature" | `08-publishing.md` |
| `affects_gameplay` | mod manifest | `true` if runs differ with the mod installed, `false` for UI/cosmetic/QoL — set honestly since it likely affects how the game or other tools classify/warn about the mod | `08-publishing.md` |
| `dependencies[].min_version` | mod manifest | your minimum required **BaseLib** (or other mod) version, keyed by manifest `id`, not Workshop numeric id; the loader orders init and fails your mod if the dependency is missing or too old | [`03-project-anatomy.md`](03-project-anatomy.md) |
| `workshop.json` `dependencies` | Workshop workspace | numeric Workshop item IDs — Steam's Required Items, separate mechanism from the manifest dependency check above (§1) | [`ModConfig.cs`](https://github.com/megacrit/sts2-mod-uploader/blob/main/src/ModConfig.cs) |

**When the game updates (Early Access):** read `<game>/release_info.json` for the new version, `dotnet build`, fix compile errors, re-decompile every patched type (a Harmony patch can still bind while its meaning changed), retest a new run and a save from the previous version, then bump `min_game_version` and `version`, publish, and upload with a change note describing what changed. [`08-publishing.md`](08-publishing.md)

**How other mods depend on yours:** they add `{ "id": "<YourModId>", "min_version": "vX.Y.Z" }` to their own manifest's `dependencies` array (your manifest id, matching your `.csproj`/folder name), and separately add your Workshop item id to their `workshop.json` `dependencies` so Steam offers to subscribe players to your mod too.

## 8. Case studies: how published STS2 Workshop mods present themselves

| | BaseLib (`3737335127`) | MintySpire2 (`3737336234`) |
|---|---|---|
| Description structure | Minimal: GitHub link, a known-issue note (Linux instability), and manual-install fallback instructions | Structured with `Features` broken into `Combat Visuals`, `Reminders`, `Other Tweaks` subsections, plus a `Credits` section crediting community contributors and linking GitHub |
| Tags | **None visible** — as a framework/library it carries no Workshop tags | `QoL` (category) + `English`, `Simplified Chinese` (language tags) |
| File size | 1.223 MB | 611.579 KB |
| Posted / updated | Jun 2 / Aug 13 (16 change notes) | Jun 2 / Aug 23 (12 change notes) |
| Update cadence | Frequent — 16 change notes in ~2.5 months, active bug-report forum with the author replying directly | Similarly frequent — 12 change notes in ~2.5 months |
| Scale | 744k subscribers, 1,175 dependent Workshop mods | 186k subscribers |

Both pages are otherwise standard Steam Workshop item pages (Description / Discussions / Comments / Change Notes tabs); neither uses `contentDescriptors` (both are all-ages QoL/framework mods). Sources: [BaseLib](https://steamcommunity.com/sharedfiles/filedetails/?id=3737335127), [MintySpire2](https://steamcommunity.com/sharedfiles/filedetails/?id=3737336234).

Back: [Resources](10-resources.md)
