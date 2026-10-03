# tests for Set-MasterVolumeMuted: plain asserts, no pester, run with
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/tests/test-mute-settings.ps1
# exit 0 when every case passes, 1 otherwise.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\mute-settings.ps1')

$script:failed = 0
$noBom = New-Object System.Text.UTF8Encoding($false)

# records one assertion result and prints it
function Assert-True([bool]$cond, [string]$name) {
    if ($cond) { Write-Host "PASS: $name" } else { Write-Host "FAIL: $name"; $script:failed++ }
}

# writes a settings file the way the game does: utf-8 without bom, crlf
function New-SettingsFile([string]$body) {
    $path = Join-Path ([IO.Path]::GetTempPath()) ("mute-" + [guid]::NewGuid() + '.save')
    [IO.File]::WriteAllText($path, $body, $noBom)
    return $path
}

$crlf = "`r`n"
$sample = "{$crlf  `"volume_ambience`": 0.5,$crlf  `"volume_master`": 0.5,$crlf  `"volume_sfx`": 0.5$crlf}$crlf"

# master volume goes to 0, every other byte stays the same
$p = New-SettingsFile $sample
$r = Set-MasterVolumeMuted $p
$after = [IO.File]::ReadAllText($p)
Assert-True ($r -eq $true) 'returns true when the key was set'
Assert-True ($after -eq $sample.Replace('"volume_master": 0.5', '"volume_master": 0.0')) 'only volume_master changes'
$bytes = [IO.File]::ReadAllBytes($p)
Assert-True (-not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB)) 'writes no byte-order mark'
Remove-Item $p

# already muted: no rewrite needed, still reports muted
$p = New-SettingsFile $sample.Replace('"volume_master": 0.5', '"volume_master": 0.0')
Assert-True ((Set-MasterVolumeMuted $p) -eq $true) 'already muted reports true'
Remove-Item $p

# integer and spacing variants match
$p = New-SettingsFile "{`"volume_master`":1}"
Set-MasterVolumeMuted $p | Out-Null
Assert-True ([IO.File]::ReadAllText($p) -eq "{`"volume_master`":0.0}") 'handles 1 with no spaces'
Remove-Item $p

# missing file: reports false and creates nothing (the game writes defaults on first run)
$missing = Join-Path ([IO.Path]::GetTempPath()) ("mute-missing-" + [guid]::NewGuid() + '.save')
Assert-True ((Set-MasterVolumeMuted $missing) -eq $false) 'missing file returns false'
Assert-True (-not (Test-Path $missing)) 'missing file is not created'

# no volume_master key: file untouched, reports false
$p = New-SettingsFile "{`"volume_sfx`": 0.5}"
Assert-True ((Set-MasterVolumeMuted $p) -eq $false) 'missing key returns false'
Assert-True ([IO.File]::ReadAllText($p) -eq "{`"volume_sfx`": 0.5}") 'missing key leaves file unchanged'
Remove-Item $p

if ($script:failed -gt 0) { Write-Host "$script:failed failed"; exit 1 }
Write-Host 'all passed'
exit 0
