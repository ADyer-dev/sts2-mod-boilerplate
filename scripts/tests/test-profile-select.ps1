# tests for Set-LastProfileId and Get-ProfileCheck: plain asserts, no pester, run with
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/tests/test-profile-select.ps1
# exit 0 when every case passes, 1 otherwise. uses temp files only; never reads the game's save folder.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\profile-select.ps1')

$script:failed = 0
$noBom = New-Object System.Text.UTF8Encoding($false)
$crlf = "`r`n"

# records one assertion result and prints it
function Assert-True([bool]$cond, [string]$name) {
    if ($cond) { Write-Host "PASS: $name" } else { Write-Host "FAIL: $name"; $script:failed++ }
}

# writes a profile.save the way the game does (utf-8 without bom, crlf) with a fixed mtime, in its own temp folder
function New-ProfileFile([string]$body, [datetime]$mtimeUtc) {
    $dir = Join-Path ([IO.Path]::GetTempPath()) ("profile-select-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $dir | Out-Null
    $path = Join-Path $dir 'profile.save'
    [IO.File]::WriteAllText($path, $body, $noBom)
    [IO.File]::SetLastWriteTimeUtc($path, $mtimeUtc)
    return $path
}

# builds a godot.log body from lines, crlf-terminated like the game's log
function New-Log([string[]]$lines) { return ($lines -join $crlf) + $crlf }

$sample = "{$crlf  `"last_profile_id`": 1,$crlf  `"schema_version`": 2$crlf}$crlf"
# a cloud-stamped time: whole seconds, as SyncLocalTimestamp leaves it
$cloudTime = [datetime]::SpecifyKind([datetime]'2026-09-01T12:00:05', 'Utc')

# --- Set-LastProfileId ---

# edit 1 -> 3: only the id changes, the mtime is the cloud-stamped one, a backup holds the original
$p = New-ProfileFile $sample $cloudTime
$prev = Set-LastProfileId -Path $p -ProfileId 3
Assert-True ($prev -eq '1') 'returns the previous id'
Assert-True ([IO.File]::ReadAllText($p) -eq $sample.Replace('"last_profile_id": 1', '"last_profile_id": 3')) 'only last_profile_id changes'
Assert-True ([IO.File]::GetLastWriteTimeUtc($p).Ticks -eq $cloudTime.Ticks) 'modified time is restored exactly'
# the game's sync compares whole unix seconds (GodotFileIo.GetLastModifiedTime); equal seconds means no re-download
$localSeconds = [DateTimeOffset]::new([IO.File]::GetLastWriteTimeUtc($p)).ToUnixTimeSeconds()
Assert-True ($localSeconds -eq [DateTimeOffset]::new($cloudTime).ToUnixTimeSeconds()) 'unix seconds match the cloud time'
$bytes = [IO.File]::ReadAllBytes($p)
Assert-True (-not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB)) 'writes no byte-order mark'
$backups = @(Get-ChildItem -Path (Split-Path $p) -Filter 'profile.save.bak-*')
Assert-True ($backups.Count -eq 1) 'one backup is written'
Assert-True ($backups.Count -eq 1 -and [IO.File]::ReadAllText($backups[0].FullName) -eq $sample) 'backup holds the original content'
Remove-Item (Split-Path $p) -Recurse

# already the wanted id: nothing written, no backup, mtime untouched
$p = New-ProfileFile $sample.Replace('"last_profile_id": 1', '"last_profile_id": 3') $cloudTime
$prev = Set-LastProfileId -Path $p -ProfileId 3
Assert-True ($prev -eq '3') 'already selected returns the same id'
Assert-True (@(Get-ChildItem -Path (Split-Path $p) -Filter 'profile.save.bak-*').Count -eq 0) 'already selected writes no backup'
Assert-True ([IO.File]::GetLastWriteTimeUtc($p).Ticks -eq $cloudTime.Ticks) 'already selected keeps the modified time'
Remove-Item (Split-Path $p) -Recurse

# no last_profile_id key: throws, file untouched
$p = New-ProfileFile "{`"schema_version`": 2}" $cloudTime
$threw = $false
try { Set-LastProfileId -Path $p -ProfileId 3 | Out-Null } catch { $threw = $true }
Assert-True $threw 'missing key throws'
Assert-True ([IO.File]::ReadAllText($p) -eq "{`"schema_version`": 2}") 'missing key leaves the file unchanged'
Remove-Item (Split-Path $p) -Recurse

# --- Get-ProfileCheck ---

$profileLine = { param($n) "[INFO] Profile-scoped data path initialized: user://steam/76561190000000000/modded/profile$n" }
$copyLine = '[INFO] Copying modded/profile.save from cloud to local. Local file exists: True Cloud save time: 9/1/2026 12:00:05 PM +00:00 Local save time: 10/6/2026 3:29:11 PM +00:00'

# wanted profile initialized
$r = Get-ProfileCheck -LogText (New-Log @('[INFO] boot', (& $profileLine 3))) -ProfileId 3 -MenuReached $true
Assert-True ($r.Status -eq 'OK' -and $r.Detail -eq 'profile3 initialized') 'matching profile is OK'

# other profile after a cloud copy: FAIL quoting the copy line, without a trailing carriage return
$r = Get-ProfileCheck -LogText (New-Log @($copyLine, (& $profileLine 1))) -ProfileId 3 -MenuReached $true
Assert-True ($r.Status -eq 'FAIL') 'cloud-restored profile is FAIL'
Assert-True ($r.Detail.Contains('initialized profile1') -and $r.Detail.Contains($copyLine)) 'cloud FAIL names the profile and quotes the copy line'
Assert-True (-not $r.Detail.Contains("`r")) 'cloud FAIL detail has no carriage return'

# other profile with no cloud copy
$r = Get-ProfileCheck -LogText (New-Log @((& $profileLine 2))) -ProfileId 3 -MenuReached $true
Assert-True ($r.Status -eq 'FAIL' -and $r.Detail.Contains('no cloud copy')) 'other profile without a copy line is FAIL'

# a copy line for another file does not count as the profile copy
$r = Get-ProfileCheck -LogText (New-Log @('[INFO] Copying modded/profile1/saves/progress.save from cloud to local.', (& $profileLine 1))) -ProfileId 3 -MenuReached $true
Assert-True ($r.Detail.Contains('no cloud copy')) 'copy line for progress.save is ignored'

# menu reached with no profile line
$r = Get-ProfileCheck -LogText (New-Log @('[INFO] boot')) -ProfileId 3 -MenuReached $true
Assert-True ($r.Status -eq 'FAIL' -and $r.Detail.Contains('no ''Profile-scoped data path initialized'' line')) 'no profile line after the menu is FAIL'

# menu not reached yet
$r = Get-ProfileCheck -LogText (New-Log @('[INFO] boot')) -ProfileId 3 -MenuReached $false
Assert-True ($r.Status -eq 'PENDING') 'no profile line before the menu is PENDING'

# empty log (game wrote nothing readable)
$r = Get-ProfileCheck -LogText '' -ProfileId 3 -MenuReached $false
Assert-True ($r.Status -eq 'PENDING') 'empty log is PENDING'

if ($script:failed -gt 0) { Write-Host "$script:failed failed"; exit 1 }
Write-Host 'all passed'
exit 0
