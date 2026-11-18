# tests for the window-parking helpers: plain asserts, no pester, run with
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/tests/test-park-windows.ps1
# exit 0 when every case passes, 1 otherwise.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\lib\park-windows.ps1')

$script:failed = 0
$noBom = New-Object System.Text.UTF8Encoding($false)

# records one assertion result and prints it
function Assert-True([bool]$cond, [string]$name) {
    if ($cond) { Write-Host "PASS: $name" } else { Write-Host "FAIL: $name"; $script:failed++ }
}

# writes a settings file the way the game does: utf-8 without bom, crlf
function New-SettingsFile([string]$body) {
    $path = Join-Path ([IO.Path]::GetTempPath()) ("park-" + [guid]::NewGuid() + '.save')
    [IO.File]::WriteAllText($path, $body, $noBom)
    return $path
}

$crlf = "`r`n"
$sample = "{$crlf  `"limit_fps_in_background`": true,$crlf  `"window_size`": {$crlf    `"X`": 1278,$crlf    `"Y`": 1408$crlf  }$crlf}$crlf"

# park x lies past the right edge of the whole virtual screen, one window width plus a gap per slot
$vs = New-Object System.Drawing.Rectangle(-1920, 0, 4480, 1440)
Assert-True ((Get-ParkX $vs 0 1920) -ge 4480 + 100) 'slot 0 starts past the virtual screen width'
Assert-True ((Get-ParkX $vs 1 1920) -ge (Get-ParkX $vs 0 1920) + 1920) 'slots do not overlap'
Assert-True ((Get-ParkX $vs 0 1920) - 1 + -1920 -ge $vs.Right) 'even from the leftmost screen origin the window is off every monitor'

# a copy's command line names its slot: host 0, clientN from --clientId N*1000
Assert-True ((Get-InstanceSlot '"C:\m\SlayTheSpire2.exe" --force-steam off --fastmp host_standard -wpos 0 0') -eq 0) 'slot: host is 0'
Assert-True ((Get-InstanceSlot '"C:\m\SlayTheSpire2.exe" --force-steam off --fastmp join --clientId 2000 --log-file "x"') -eq 2) 'slot: clientId 2000 is 2'
Assert-True ((Get-InstanceSlot '') -eq 0) 'slot: unknown command line falls back to 0'

# limit_fps_in_background goes to false, every other byte stays the same
$p = New-SettingsFile $sample
Assert-True ((Set-BackgroundFpsUnlimited $p) -eq $true) 'fps: returns true when the key was set'
Assert-True ([IO.File]::ReadAllText($p) -eq $sample.Replace('"limit_fps_in_background": true', '"limit_fps_in_background": false')) 'fps: only the flag changes'
Assert-True ((Set-BackgroundFpsUnlimited $p) -eq $true) 'fps: already false reports true'
Remove-Item $p

# window_size becomes the parked size, every other byte stays the same
$p = New-SettingsFile $sample
Assert-True ((Set-ParkedWindowSize $p) -eq $true) 'size: returns true when the key was set'
$expected = $sample.Replace('"X": 1278', '"X": 1920').Replace('"Y": 1408', '"Y": 1080')
Assert-True ([IO.File]::ReadAllText($p) -eq $expected) 'size: only window_size changes'
$bytes = [IO.File]::ReadAllBytes($p)
Assert-True (-not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB)) 'size: writes no byte-order mark'
Remove-Item $p
Assert-True ($ParkedWindowSize.Width -ge 1280 -and $ParkedWindowSize.Height -ge 720) 'parked size is at least 1280x720'

# missing file and missing keys: false, nothing created or changed
$missing = Join-Path ([IO.Path]::GetTempPath()) ("park-missing-" + [guid]::NewGuid() + '.save')
Assert-True ((Set-BackgroundFpsUnlimited $missing) -eq $false) 'fps: missing file returns false'
Assert-True ((Set-ParkedWindowSize $missing) -eq $false) 'size: missing file returns false'
Assert-True (-not (Test-Path $missing)) 'missing file is not created'
$p = New-SettingsFile "{`"volume_sfx`": 0.5}"
Assert-True ((Set-BackgroundFpsUnlimited $p) -eq $false) 'fps: missing key returns false'
Assert-True ((Set-ParkedWindowSize $p) -eq $false) 'size: missing key returns false'
Assert-True ([IO.File]::ReadAllText($p) -eq "{`"volume_sfx`": 0.5}") 'missing keys leave file unchanged'
Remove-Item $p

if ($script:failed -gt 0) { Write-Host "$script:failed failed"; exit 1 }
Write-Host 'all passed'
exit 0
