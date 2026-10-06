# save-profile selection and its log check for test-cycle.ps1.
# dot-sourced by test-cycle.ps1; covered by scripts/tests/test-profile-select.ps1.

<#
.SYNOPSIS
sets "last_profile_id" in one profile.save and keeps the file's modified time.

.PARAMETER Path
full path to the modded profile.save (%APPDATA%\SlayTheSpire2\steam\<id>\modded\profile.save).

.PARAMETER ProfileId
profile to select, 1-3.

.OUTPUTS
string. the id the file held before the call. when it already equals ProfileId nothing is written.

.NOTES
the game's steam cloud sync (CloudSaveStore.SyncCloudToLocal) re-downloads profile.save whenever the local
modified time (whole unix seconds, GodotFileIo.GetLastModifiedTime) differs from the cloud copy's; after each sync
it stamps the local file with the cloud time. a plain edit bumps the mtime and gets overwritten, so the original
mtime is restored after writing. this only holds when local and cloud were in sync; Get-ProfileCheck catches the
other case after launch. a backup (profile.save.bak-<timestamp>) is copied next to the file before the edit, and
the file is written as utf-8 without a bom because the game writes it that way.

.EXAMPLE
Set-LastProfileId -Path "$env:APPDATA\SlayTheSpire2\steam\7656...\modded\profile.save" -ProfileId 3
#>
function Set-LastProfileId([string]$Path, [ValidateRange(1, 3)][int]$ProfileId) {
    $json = [IO.File]::ReadAllText($Path)
    $pattern = '"last_profile_id":\s*(\d+)'
    $m = [regex]::Match($json, $pattern)
    if (-not $m.Success) { throw "No last_profile_id in $Path; launch the game modded once so it writes the file, then rerun." }
    $current = $m.Groups[1].Value
    if ($current -eq "$ProfileId") { return $current }

    $originalMtime = [IO.File]::GetLastWriteTimeUtc($Path)
    Copy-Item -LiteralPath $Path "$Path.bak-$(Get-Date -Format yyyyMMddHHmmss)"
    $json = [regex]::Replace($json, $pattern, "`"last_profile_id`": $ProfileId")
    [IO.File]::WriteAllText($Path, $json, (New-Object Text.UTF8Encoding($false)))
    [IO.File]::SetLastWriteTimeUtc($Path, $originalMtime)
    return $current
}

<#
.SYNOPSIS
reads a game log and reports whether the wanted profile was initialized.

.PARAMETER LogText
whole godot.log text of the launched session.

.PARAMETER ProfileId
profile that Set-LastProfileId selected.

.PARAMETER MenuReached
true once the log shows the main menu.

.OUTPUTS
pscustomobject with Status ('OK', 'FAIL' or 'PENDING') and Detail (one line for the test-cycle table).

.NOTES
the game initializes the profile right after the cloud sync and before the main menu (NGame startup), so once the
menu is reached a missing or different profile is a failure, not a pending one. when steam cloud restored
profile.save the log has a "Copying ... profile.save from cloud to local" line, which the detail quotes.

.EXAMPLE
$check = Get-ProfileCheck -LogText (Get-Content godot.log -Raw) -ProfileId 3 -MenuReached $true
#>
function Get-ProfileCheck([string]$LogText, [int]$ProfileId, [bool]$MenuReached) {
    if (-not $LogText) { $LogText = '' }
    $seen = [regex]::Match($LogText, 'Profile-scoped data path initialized: \S*profile(\d+)').Groups[1].Value
    if ($seen -eq "$ProfileId") { return [pscustomobject]@{ Status = 'OK'; Detail = "profile$seen initialized" } }
    if ($seen) {
        $cloudCopied = [regex]::Match($LogText, '(?m)^.*Copying \S*profile\.save from cloud to local.*$').Value.Trim()
        $why = if ($cloudCopied) { "steam cloud overwrote the edited profile.save: $cloudCopied. Local and cloud copies were out of sync; launch once and switch to profile $ProfileId in game so the game uploads it, then rerun" } else { 'the log shows no cloud copy of profile.save; read the log' }
        return [pscustomobject]@{ Status = 'FAIL'; Detail = "wanted profile$ProfileId but the game initialized profile$seen. $why" }
    }
    if ($MenuReached) { return [pscustomobject]@{ Status = 'FAIL'; Detail = "wanted profile$ProfileId but the log has no 'Profile-scoped data path initialized' line" } }
    return [pscustomobject]@{ Status = 'PENDING'; Detail = 'main menu not reached, so the profile is unverified' }
}
