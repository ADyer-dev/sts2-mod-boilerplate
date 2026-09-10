<#
.SYNOPSIS
  Launches Slay the Spire 2 through Steam and returns immediately.

.DESCRIPTION
  Uses the steam:// protocol so Steamworks, cloud saves and Workshop mods initialize exactly as they do from the
  Steam client. Optionally closes a running copy first and passes launch arguments the game understands.

.PARAMETER Restart
  Close a running game before launching.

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

if ($Restart) {
    $running = Get-Process -Name SlayTheSpire2 -ErrorAction SilentlyContinue
    if ($running) {
        Write-Host 'Closing Slay the Spire 2...'
        $running | Stop-Process -Force
        $running | Wait-Process -Timeout 30 -ErrorAction SilentlyContinue
    }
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
