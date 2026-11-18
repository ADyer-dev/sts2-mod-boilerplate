<#
.SYNOPSIS
  Moves the local co-op test windows on-screen (-Show) or past the right edge of every monitor (-Park).

.DESCRIPTION
  Acts only on SlayTheSpire2.exe copies started from the mp-test mirror (<SandboxDir>\game); the play game is
  never inspected or touched. Windows move without being activated, so focus stays where it is, and a
  minimized copy is restored without focus. Parked windows keep drawing (Godot stops drawing only minimized
  windows), so the verify harness keeps getting real screenshots. Never launches, closes or resizes anything.

.PARAMETER Show
  Tile the copies left to right on the primary monitor, host first. Use it when you must click in a window
  (for example the first-run mod warning) or watch a run.

.PARAMETER Park
  Put each copy in its own column past the right edge of all monitors (same spots as mp-test.ps1 -Park).

.PARAMETER SandboxDir
  Root of the mirror. Default: %LOCALAPPDATA%\sts2-mp-test.

.EXAMPLE
  powershell -File scripts/mp-windows.ps1 -Show
  powershell -File scripts/mp-windows.ps1 -Park
#>
[CmdletBinding()]
param(
    [switch]$Show,
    [switch]$Park,
    [string]$SandboxDir = (Join-Path $env:LOCALAPPDATA 'sts2-mp-test')
)

$ErrorActionPreference = 'Stop'
if ($Show -eq $Park) {
    Write-Host 'Pass exactly one of -Show or -Park.' -ForegroundColor Yellow
    exit 2
}
. (Join-Path $PSScriptRoot 'lib\park-windows.ps1')

Add-Type -Namespace Sts2MpTest -Name Win32 -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int cmdShow);
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
'@
# SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE: move only, keep z-order and focus
$moveOnly = [uint32](0x0001 -bor 0x0004 -bor 0x0010)
$swShowNoActivate = 4

$mirrorPrefix = (Join-Path $SandboxDir 'game').TrimEnd('\') + '\'
# only mirror copies count; the play game's path is outside the prefix
$copies = @(Get-CimInstance Win32_Process -Filter "Name = 'SlayTheSpire2.exe'" |
    Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($mirrorPrefix, [StringComparison]::OrdinalIgnoreCase) })
if ($copies.Count -eq 0) {
    Write-Host "No test copies are running from $mirrorPrefix. Start them with mp-test.ps1." -ForegroundColor Yellow
    exit 1
}

$virtual = [System.Windows.Forms.SystemInformation]::VirtualScreen
$work = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$count = $copies.Count
$moved = 0
foreach ($c in $copies) {
    $hwnd = (Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue).MainWindowHandle
    if (-not $hwnd -or $hwnd -eq [IntPtr]::Zero) { Write-Host "pid $($c.ProcessId): no window yet, skipped" -ForegroundColor Yellow; continue }
    $slot = Get-InstanceSlot $c.CommandLine
    if ($Park) {
        # absolute coordinates: virtual left plus the same offset mp-test.ps1 passes to -wpos
        $x = $virtual.Left + (Get-ParkX $virtual $slot $ParkedWindowSize.Width)
        $y = $work.Top
    } else {
        # windows overlap when wider than their column; each one's left edge stays reachable
        $x = $work.Left + [int]($slot * $work.Width / $count)
        $y = $work.Top
    }
    if ([Sts2MpTest.Win32]::IsIconic($hwnd)) { [Sts2MpTest.Win32]::ShowWindow($hwnd, $swShowNoActivate) | Out-Null }
    if ([Sts2MpTest.Win32]::SetWindowPos($hwnd, [IntPtr]::Zero, $x, $y, 0, 0, $moveOnly)) { $moved++ }
    else { Write-Host "pid $($c.ProcessId): move failed" -ForegroundColor Yellow }
    Write-Host ("slot {0} pid {1} -> {2},{3}" -f $slot, $c.ProcessId, $x, $y)
}
$verb = 'shown'
if ($Park) { $verb = 'parked' }
Write-Host "$moved of $count test windows $verb."
if ($moved -lt $count) { exit 1 }
exit 0
