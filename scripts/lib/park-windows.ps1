# window-parking helpers: test windows sit past the right edge of every monitor, never minimized, so godot keeps
# drawing them and the verify harness gets real screenshots without the windows covering the desktop.
# dot-sourced by mp-test.ps1 and mp-windows.ps1; covered by scripts/tests/test-park-windows.ps1.

Add-Type -AssemblyName System.Windows.Forms

# parked window size: the screenshot reference space, so captures are 1:1; at least 1280x720 keeps evidence legible
$ParkedWindowSize = New-Object System.Drawing.Size(1920, 1080)

<#
.SYNOPSIS
x offset that parks the window in one slot off every monitor.

.PARAMETER VirtualScreen
bounds of all monitors together ([System.Windows.Forms.SystemInformation]::VirtualScreen).

.PARAMETER Slot
0 for the host, n for clientn; each slot gets its own column so parked windows never overlap.

.PARAMETER Width
window width in pixels.

.OUTPUTS
int. offset for -wpos or an absolute-from-left x for SetWindowPos.

.NOTES
the game adds the current screen's origin to -wpos, and that origin is never left of the virtual screen, so an
offset of the full virtual width plus a gap lands past the right edge from any monitor.

.EXAMPLE
Get-ParkX ([System.Windows.Forms.SystemInformation]::VirtualScreen) 0 1920
#>
function Get-ParkX([System.Drawing.Rectangle]$VirtualScreen, [int]$Slot, [int]$Width) {
    $gap = 100
    return [int]($VirtualScreen.Width + $gap + $Slot * ($Width + $gap))
}

<#
.SYNOPSIS
slot of a running test copy, read from its command line.

.PARAMETER CommandLine
the process command line (Win32_Process.CommandLine).

.OUTPUTS
int. 0 for the host or an unreadable line; n for the client started with --clientId n*1000 (mp-test.ps1 ids).

.EXAMPLE
Get-InstanceSlot '... --fastmp join --clientId 2000'   # 2
#>
function Get-InstanceSlot([string]$CommandLine) {
    if ($CommandLine -match '--clientId\s+"?([0-9]+)') { return [int]([int]$Matches[1] / 1000) }
    return 0
}

<#
.SYNOPSIS
replaces one regex match in a settings.save file, keeping every other byte.

.PARAMETER Path
full path to a copy's settings.save.

.PARAMETER Pattern
regex for the value; must match for the edit to happen.

.PARAMETER Replacement
regex replacement string.

.OUTPUTS
bool. true when the file now holds the value; false when the file or the key is missing.

.NOTES
writes utf-8 without a bom like the game does; a missing file is left alone (the game creates defaults on a
copy's first run).
#>
function Set-SettingsValue([string]$Path, [string]$Pattern, [string]$Replacement) {
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $text = [IO.File]::ReadAllText($Path)
    if ($text -notmatch $Pattern) { return $false }
    $updated = [regex]::Replace($text, $Pattern, $Replacement)
    if ($updated -ne $text) {
        [IO.File]::WriteAllText($Path, $updated, (New-Object System.Text.UTF8Encoding($false)))
    }
    return $true
}

<#
.SYNOPSIS
sets "limit_fps_in_background" to false so an unfocused test copy is not capped at 30 fps on the menu and lobby.

.PARAMETER Path
full path to a copy's settings.save (%APPDATA%\SlayTheSpire2\default\<id>\settings.save).

.OUTPUTS
bool. see Set-SettingsValue.

.EXAMPLE
Set-BackgroundFpsUnlimited "$env:APPDATA\SlayTheSpire2\default\1\settings.save"
#>
function Set-BackgroundFpsUnlimited([string]$Path) {
    return Set-SettingsValue $Path '("limit_fps_in_background"\s*:\s*)(true|false)' '${1}false'
}

<#
.SYNOPSIS
sets "window_size" to $ParkedWindowSize; the game applies it after -wpos.

.PARAMETER Path
full path to a copy's settings.save.

.OUTPUTS
bool. see Set-SettingsValue.

.EXAMPLE
Set-ParkedWindowSize "$env:APPDATA\SlayTheSpire2\default\1000\settings.save"
#>
function Set-ParkedWindowSize([string]$Path) {
    $pattern = '("window_size"\s*:\s*\{\s*"X"\s*:\s*)-?[0-9]+(\s*,\s*"Y"\s*:\s*)-?[0-9]+'
    return Set-SettingsValue $Path $pattern ('${1}' + $ParkedWindowSize.Width + '${2}' + $ParkedWindowSize.Height)
}
