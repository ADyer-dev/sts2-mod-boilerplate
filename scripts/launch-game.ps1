<#
.SYNOPSIS
  Launches Slay the Spire 2 through Steam and returns immediately.

.DESCRIPTION
  Uses the steam:// protocol so Steamworks, cloud saves and Workshop mods initialize exactly as they do from the
  Steam client. Optionally closes a running copy first and passes launch arguments the game understands.

.PARAMETER Restart
  Close a running game before launching. For a human at the keyboard only: the player may be mid-run and
  nothing here can tell. Automation must launch without it and ask the player to close the game instead.

.PARAMETER NoMods
  Launch with the game's `nomods` argument (vanilla saves, no mod loading).

.PARAMETER Arguments
  Extra arguments forwarded to the game, e.g. '--remote-debug tcp://127.0.0.1:6007'.

.EXAMPLE
  pwsh scripts/launch-game.ps1
  pwsh scripts/launch-game.ps1 -Restart
  pwsh scripts/launch-game.ps1 -NoMods
#>
[CmdletBinding()]
param(
    [switch]$Restart,
    [switch]$NoMods,
    [string[]]$Arguments = @()
)

$ErrorActionPreference = 'Stop'
$appId = 2868840

$running = Get-Process -Name SlayTheSpire2 -ErrorAction SilentlyContinue
if ($running -and -not $Restart) {
    # a second steam launch of a running game just focuses it; say so instead of pretending to relaunch
    Write-Host "Slay the Spire 2 is already running (pid $($running.Id -join ',')). Close it yourself, or a human may pass -Restart." -ForegroundColor Yellow
    exit 1
}
if ($running -and $Restart) {
    Write-Host 'Closing Slay the Spire 2 (-Restart)...'
    $running | Stop-Process -Force
    $running | Wait-Process -Timeout 30 -ErrorAction SilentlyContinue
}

$args = @()
if ($NoMods) { $args += 'nomods' }
$args += $Arguments

if ($args.Count -eq 0) {
    # plain protocol launch; identical to pressing play in steam
    Start-Process "steam://rungameid/$appId"
} else {
    # arguments need steam.exe -applaunch; the protocol form cannot carry them
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamExe
    if (-not (Test-Path $steam)) { throw "steam.exe not found at $steam" }
    Start-Process $steam -ArgumentList (@('-applaunch', $appId) + $args)
}

Write-Host "Launched Slay the Spire 2 via Steam$(if ($args) { " with args: $($args -join ' ')" })."
