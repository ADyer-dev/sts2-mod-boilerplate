# sets master volume to 0 in a test copy's settings.save so local co-op windows launch silent.
# dot-sourced by mp-test.ps1; covered by scripts/tests/test-mute-settings.ps1.

<#
.SYNOPSIS
sets "volume_master" to 0.0 in one settings.save file.

.PARAMETER Path
full path to a copy's settings.save (%APPDATA%\SlayTheSpire2\default\<id>\settings.save).

.OUTPUTS
bool. true when the file now has master volume 0; false when the file or the key is missing.

.NOTES
edits only the one value with a regex so the rest of the file stays byte-identical, and writes utf-8
without a bom because the game writes it that way. a missing file is left alone: the game creates
defaults on a copy's first run, so that one run plays sound and every later launch is silent.

.EXAMPLE
Set-MasterVolumeMuted "$env:APPDATA\SlayTheSpire2\default\1\settings.save"
#>
function Set-MasterVolumeMuted([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $text = [IO.File]::ReadAllText($Path)
    $pattern = '("volume_master"\s*:\s*)[0-9]+(\.[0-9]+)?'
    if ($text -notmatch $pattern) { return $false }
    $muted = [regex]::Replace($text, $pattern, '${1}0.0')
    if ($muted -ne $text) {
        [IO.File]::WriteAllText($Path, $muted, (New-Object System.Text.UTF8Encoding($false)))
    }
    return $true
}
