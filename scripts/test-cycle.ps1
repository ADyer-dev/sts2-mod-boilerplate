<#
.SYNOPSIS
  Restarts Slay the Spire 2 into a chosen save profile and verifies from the log that a mod loaded.

.DESCRIPTION
  The repeatable "new version -> in game" check:
    1. closes the game if it is running,
    2. makes sure the local build in <game>/mods/<id>/ is the copy the game will keep: when the same mod is also
       installed from the Steam Workshop, the game loads whichever copy has the higher manifest version and, on a
       tie, the local one (ModManager.RemoveDisabledMods). A local build older than the published item is silently
       ignored, so the script refuses to launch in that case,
    3. optionally selects a save profile by editing last_profile_id in the modded profile.save (backup kept). The
     edit keeps the file's modified time so the game's Steam cloud sync does not treat it as stale and restore the
     cloud copy; the profile the game actually initialized is checked from the log and a mismatch fails the run,
    4. launches through Steam,
    5. watches the new log for three milestones: the profile being initialized, the mod's initialization line,
       and the main menu being reached, and reads which copy the game kept when both were present,
    6. prints a pass/fail table and exits 0 or 1.
  The mod to verify defaults to the project in the current directory (manifest next to the .csproj). The Workshop
  copy is located through <repo>/workshop/mod_id.txt (the published item id) in the game's own Steam library.

.PARAMETER Profile
  Save profile to select before launching (1-3). Omit to keep the game's current selection.

.PARAMETER ModId
  Manifest id to look for. Default: read from <cwd>/<project>.json.

.PARAMETER ModName
  Manifest display name to look for. Default: read from the same manifest.

.PARAMETER TimeoutSec
  How long to wait for the main menu. Default 180; the game takes 40-60 s on a cold start.

.PARAMETER DryRun
  Print every step without closing, editing or launching anything.

.PARAMETER CloseRunningGame
  Allow the script to stop a running game. Without it the script refuses to continue while the game is open,
  because the player may be mid-run and the game has no "is a run active" signal the script can trust.
  Meant for a human at the keyboard; automation must not pass it.

.EXAMPLE
  pwsh scripts/test-cycle.ps1 -Profile 3
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 3)] [int]$Profile,
    [string]$ModId,
    [string]$ModName,
    [int]$TimeoutSec = 180,
    [switch]$DryRun,
    [switch]$CloseRunningGame
)

$ErrorActionPreference = 'Stop'
$appId = 2868840
$userData = Join-Path $env:APPDATA 'SlayTheSpire2'
$logDir = Join-Path $userData 'logs'

# resolve the mod from the manifest in the current directory; the manifest version is needed for the workshop
# comparison even when -ModId and -ModName are given
$repoRoot = $null; $localVersion = $null
$csproj = Get-ChildItem -Path (Get-Location) -Filter '*.csproj' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($csproj) {
    $repoRoot = $csproj.DirectoryName
    $manifestPath = Join-Path $repoRoot "$([IO.Path]::GetFileNameWithoutExtension($csproj.Name)).json"
    if (Test-Path $manifestPath) {
        $manifest = Get-Content $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if (-not $ModId) { $ModId = $manifest.id }
        if (-not $ModName) { $ModName = $manifest.name }
        $localVersion = $manifest.version
    }
}
if (-not $ModId -or -not $ModName) { throw 'Run from a mod project folder or pass -ModId and -ModName.' }

$results = New-Object System.Collections.Generic.List[object]
function Add-Step([string]$Step, [string]$Status, [string]$Detail) { $results.Add([pscustomobject]@{ Step = $Step; Status = $Status; Detail = $Detail }) }

# game folder: local.props override, then the registry, then every steam library (same order as the build)
function Find-GamePath {
    if ($repoRoot) {
        $props = Join-Path $repoRoot 'local.props'
        if (Test-Path $props) {
            $m = [regex]::Match((Get-Content $props -Raw), '<Sts2Path>\s*([^<]+?)\s*</Sts2Path>')
            if ($m.Success -and (Test-Path (Join-Path $m.Groups[1].Value 'release_info.json'))) { return $m.Groups[1].Value }
        }
    }
    $candidates = @()
    try { $candidates += (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Steam App 2868840' -ErrorAction Stop).InstallLocation } catch {}
    try {
        $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
        $candidates += Join-Path $steam 'steamapps\common\Slay the Spire 2'
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
                $candidates += Join-Path ($m.Groups[1].Value -replace '\\\\', '\') 'steamapps\common\Slay the Spire 2'
            }
        }
    } catch {}
    $candidates += 'C:\Program Files (x86)\Steam\steamapps\common\Slay the Spire 2'
    return $candidates | Where-Object { $_ -and (Test-Path (Join-Path $_ 'release_info.json')) } | Select-Object -First 1
}

# "v1.2.3" -> comparable [int[]]; $null when the game's SemanticVersion parser would also give up, in which case the
# game keeps the local copy
function Parse-Version([string]$text) {
    if (-not $text) { return $null }
    $m = [regex]::Match($text.Trim(), '^v?(\d+)\.(\d+)\.(\d+)')
    if (-not $m.Success) { return $null }
    return @([int]$m.Groups[1].Value, [int]$m.Groups[2].Value, [int]$m.Groups[3].Value)
}
function Compare-Version([int[]]$a, [int[]]$b) {
    for ($i = 0; $i -lt 3; $i++) { if ($a[$i] -ne $b[$i]) { return $a[$i] - $b[$i] } }
    return 0
}

# 1. the game must not be running. it is only stopped when a human explicitly asked for it with
#    -CloseRunningGame; otherwise refuse before touching the profile file, so a mid-run player loses nothing.
$running = Get-Process -Name SlayTheSpire2 -ErrorAction SilentlyContinue
if ($running) {
    if ($DryRun) { Add-Step 'close game' 'DRY' "running as pid $($running.Id -join ','); would $(if ($CloseRunningGame) { 'stop it' } else { 'refuse' })" }
    elseif (-not $CloseRunningGame) {
        Write-Host "Slay the Spire 2 is running (pid $($running.Id -join ',')). Close it yourself, then rerun." -ForegroundColor Yellow
        Write-Host 'Nothing was changed. (-CloseRunningGame lets a human force it; automation must not.)'
        exit 1
    }
    else {
        $running | Stop-Process -Force
        $running | Wait-Process -Timeout 30 -ErrorAction SilentlyContinue
        Add-Step 'close game' 'OK' 'stopped running instance (-CloseRunningGame)'
    }
} else { Add-Step 'close game' 'OK' 'not running' }

# 2. which copy will the game keep? the local build must exist, and when the workshop item is installed too its
#    version must not be higher than the local manifest's, or the game disables the local build and the test
#    silently runs the published one. refuse before touching anything else in that case.
$gamePath = Find-GamePath
$workshopVersion = $null; $workshopManifest = $null
if (-not $gamePath) {
    Add-Step 'local copy' 'FAIL' 'game folder not found (registry, steam libraries, local.props Sts2Path)'
} else {
    $localManifest = Join-Path $gamePath "mods\$ModId\$ModId.json"
    if (Test-Path $localManifest) {
        $deployed = (Get-Content $localManifest -Raw -Encoding UTF8 | ConvertFrom-Json).version
        Add-Step 'local copy' 'OK' "$deployed deployed in $(Join-Path $gamePath "mods\$ModId")"
        if ($localVersion -and $deployed -ne $localVersion) { Add-Step 'local copy' 'FAIL' "deployed manifest is $deployed but the repo manifest is $localVersion; run dotnet build or dotnet publish first" }
    } else {
        Add-Step 'local copy' 'FAIL' "nothing deployed at $localManifest; run dotnet build or dotnet publish first"
    }

    $itemIdFile = if ($repoRoot) { Join-Path $repoRoot 'workshop\mod_id.txt' } else { $null }
    if ($itemIdFile -and (Test-Path $itemIdFile)) {
        $itemId = (Get-Content $itemIdFile -Raw).Trim()
        # the workshop content folder sits in the same steam library as the game: <library>/steamapps/workshop/content/<app>/<item>
        $workshopDir = Join-Path (Split-Path (Split-Path $gamePath -Parent) -Parent) "workshop\content\$appId\$itemId"
        $workshopManifest = Get-ChildItem -Path $workshopDir -Filter "$ModId.json" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $workshopManifest) {
            Add-Step 'workshop copy' 'OK' "item $itemId is not installed (not subscribed, or not downloaded yet); only the local build exists"
        } else {
            $workshopVersion = (Get-Content $workshopManifest.FullName -Raw -Encoding UTF8 | ConvertFrom-Json).version
            $lv = Parse-Version $localVersion; $wv = Parse-Version $workshopVersion
            if (-not $lv -or -not $wv) {
                Add-Step 'workshop copy' 'OK' "item $itemId is $workshopVersion, local is $localVersion; a version the game cannot parse makes it keep the local build"
            } elseif ((Compare-Version $wv $lv) -gt 0) {
                Add-Step 'workshop copy' 'FAIL' "item $itemId is $workshopVersion, newer than the local $localVersion, so the game would disable the local build. Bump the manifest version (at least $workshopVersion) or unsubscribe, then rerun"
            } else {
                Add-Step 'workshop copy' 'OK' "item $itemId is $workshopVersion, local is $localVersion; the game will disable the workshop copy and keep the local build"
            }
        }
    } else {
        Add-Step 'workshop copy' 'OK' 'no workshop/mod_id.txt in the repo; nothing published to compete with'
    }
}
$blocked = $results | Where-Object { $_.Status -eq 'FAIL' }
if ($blocked -and -not $DryRun) {
    $results | Format-Table -AutoSize -Wrap
    Write-Host "FAIL before launch: $($blocked.Step -join ', '). Nothing was changed." -ForegroundColor Red
    exit 1
}

# 3. select profile: the modded account folder is what a modded launch reads
if ($Profile) {
    $profileFile = Get-ChildItem -Path (Join-Path $userData 'steam') -Filter 'profile.save' -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.DirectoryName -match '\\modded$' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $profileFile) { throw "No modded profile.save found under $userData\steam; launch the game modded once first." }
    $current = [regex]::Match((Get-Content $profileFile.FullName -Raw -Encoding UTF8), '"last_profile_id":\s*(\d+)').Groups[1].Value
    if ($DryRun) { Add-Step 'select profile' 'DRY' "would set last_profile_id $current -> $Profile in $($profileFile.FullName)" }
    elseif ($current -eq "$Profile") { Add-Step 'select profile' 'OK' "already $Profile" }
    else {
        Copy-Item $profileFile.FullName "$($profileFile.FullName).bak-$(Get-Date -Format yyyyMMddHHmmss)"
        # the game's steam cloud sync (CloudSaveStore.SyncCloudToLocal) re-downloads profile.save whenever the local
        # modified time (whole seconds) differs from the cloud copy's; after each sync it stamps the local file with the
        # cloud time. a plain edit bumps the mtime and gets overwritten, so restore the original mtime after writing.
        # this only holds when local and cloud were in sync; the post-launch profile check catches the other case.
        $originalMtime = $profileFile.LastWriteTimeUtc
        $json = Get-Content $profileFile.FullName -Raw -Encoding UTF8
        $json = [regex]::Replace($json, '"last_profile_id":\s*\d+', "`"last_profile_id`": $Profile")
        [IO.File]::WriteAllText($profileFile.FullName, $json, (New-Object Text.UTF8Encoding($false)))
        [IO.File]::SetLastWriteTimeUtc($profileFile.FullName, $originalMtime)
        Add-Step 'select profile' 'OK' "last_profile_id $current -> $Profile (mtime kept so the cloud sync sees no change)"
    }
}

# 4. launch via steam. the game always writes to godot.log and, at startup, rotates the previous session's
#    file to godot<timestamp>.log; the timestamped files are therefore old sessions, never the live one
$liveLog = Join-Path $logDir 'godot.log'
$launchedAt = Get-Date
if ($DryRun) {
    Add-Step 'launch' 'DRY' "would start steam://rungameid/$appId and wait up to $TimeoutSec s"
    Add-Step 'verify' 'DRY' "would look for: profile$Profile init, `"Finished mod initialization for '$ModName' ($ModId)`", main menu"
    $results | Format-Table -AutoSize -Wrap; exit 0
}
Start-Process "steam://rungameid/$appId"
Add-Step 'launch' 'OK' "steam://rungameid/$appId"

$deadline = (Get-Date).AddSeconds($TimeoutSec)
$log = $null
while (-not $log -and (Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 2
    # the live log counts as new once the game has written to it after launch
    $candidate = Get-Item $liveLog -ErrorAction SilentlyContinue
    if ($candidate -and $candidate.LastWriteTime -gt $launchedAt -and $candidate.Length -gt 0) { $log = $candidate }
}
if (-not $log) { Add-Step 'log' 'FAIL' "godot.log was not rewritten in $logDir within $TimeoutSec s"; $results | Format-Table -AutoSize -Wrap; exit 1 }
Add-Step 'log' 'OK' "$($log.Name) (rewritten $($log.LastWriteTime.ToString('HH:mm:ss')))"

# 5. wait for milestones; the log is read whole each poll because the game keeps it open
$modLine = "Finished mod initialization for '$ModName' ($ModId)"
$seenProfile = $null; $seenMod = $false; $seenMenu = $false; $errors = @()
while ((Get-Date) -lt $deadline -and -not $seenMenu) {
    Start-Sleep -Seconds 3
    $text = Get-Content $log.FullName -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    if (-not $text) { continue }
    if (-not $seenProfile) { $m = [regex]::Match($text, 'Profile-scoped data path initialized: \S*profile(\d+)'); if ($m.Success) { $seenProfile = $m.Groups[1].Value } }
    if (-not $seenMod -and $text.Contains($modLine)) { $seenMod = $true }
    if ($text -match '\[Startup\] Time to main menu:') { $seenMenu = $true }
}
$text = Get-Content $log.FullName -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
$errors = @([regex]::Matches($text, "(?m)^.*\[ERROR\].*$ModId.*$") | ForEach-Object { $_.Value.Trim() } | Select-Object -First 5)

Add-Step 'mod initialized' $(if ($seenMod) { 'OK' } else { 'FAIL' }) $modLine
# which copy did the game load? the loader names the dll it loads, which is the one authoritative line. the Mods menu
# switch is per copy: "Skipping loading mod <id>, it is set to disabled in settings" can refer to the workshop copy
# alone, in which case the local build still loads and no duplicate comparison happens
$disabledInSettings = $text -match "Skipping loading mod $ModId, it is set to disabled in settings"
$loadedDll = [regex]::Match($text, "Loading assembly DLL (?<path>[^\r\n]*\\$ModId\.dll)").Groups['path'].Value
if ($loadedDll -and $gamePath -and $loadedDll.StartsWith((Join-Path $gamePath 'mods'), [StringComparison]::OrdinalIgnoreCase)) {
    Add-Step 'copy loaded' 'OK' "local build: $loadedDll"
} elseif ($loadedDll -match '\\workshop\\content\\') {
    $why = if ($text -match "Mod with ID $ModId .*disabling the local version") { 'the workshop copy is newer; bump the manifest version' } elseif ($disabledInSettings) { 'the local copy is switched off in the Mods menu; enable it there' } else { 'read the log' }
    Add-Step 'copy loaded' 'FAIL' "the workshop copy loaded, not the local build ($why): $loadedDll"
} elseif ($loadedDll) {
    Add-Step 'copy loaded' 'FAIL' "loaded from an unexpected place: $loadedDll"
} elseif ($seenMod) {
    Add-Step 'copy loaded' 'FAIL' 'the mod initialized but no "Loading assembly DLL" line names it; read the log'
} else {
    Add-Step 'copy loaded' 'FAIL' 'no copy loaded'
}
if ($disabledInSettings -and -not $seenMod) { Add-Step 'mod enabled' 'FAIL' 'every copy is switched off in the game''s Mods menu; enable the mod there (the game restarts) and rerun' }
elseif ($disabledInSettings) { Add-Step 'mod enabled' 'OK' 'one copy is switched off in the Mods menu; the other loaded (see copy loaded)' }
else { Add-Step 'mod enabled' 'OK' 'not switched off in the Mods menu' }
# the profile is initialized right after the cloud sync and before the main menu, so once the menu is reached a
# missing or different profile is a real failure, not a pending one. exit code 1 via the FAIL row below.
if ($Profile) {
    $cloudCopied = [regex]::Match($text, '(?m)^.*Copying \S*profile\.save from cloud to local.*$').Value.Trim()
    if ($seenProfile -eq "$Profile") { Add-Step 'profile' 'OK' "profile$seenProfile initialized" }
    elseif ($seenProfile) {
        $why = if ($cloudCopied) { "steam cloud overwrote the edited profile.save: $cloudCopied. Local and cloud copies were out of sync; launch once and switch to profile $Profile in game so the game uploads it, then rerun" } else { 'the log shows no cloud copy of profile.save; read the log' }
        Add-Step 'profile' 'FAIL' "wanted profile$Profile but the game initialized profile$seenProfile. $why"
    }
    elseif ($seenMenu) { Add-Step 'profile' 'FAIL' "wanted profile$Profile but the log has no 'Profile-scoped data path initialized' line" }
    else { Add-Step 'profile' 'PENDING' 'main menu not reached, so the profile is unverified' }
}
Add-Step 'main menu' $(if ($seenMenu) { 'OK' } else { 'FAIL' }) $(if ($seenMenu) { 'reached' } else { "not reached within $TimeoutSec s (first launch after a mod change shows a consent dialog that must be clicked)" })
Add-Step 'errors' $(if ($errors.Count) { 'FAIL' } else { 'OK' }) $(if ($errors.Count) { $errors -join "`n" } else { "no [ERROR] lines mention $ModId" })

$results | Format-Table -AutoSize -Wrap
$failed = $results | Where-Object { $_.Status -eq 'FAIL' }
if ($failed) { Write-Host "FAIL: $($failed.Step -join ', ')" -ForegroundColor Red; exit 1 }
Write-Host "PASS: $ModName loaded; game is at the main menu." -ForegroundColor Green
exit 0
