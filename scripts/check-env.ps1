<#
.SYNOPSIS
  Verifies every prerequisite for building and running this mod on Windows and prints a pass/fail table.

.DESCRIPTION
  Checks: .NET SDK 9, the Slay the Spire 2 install (and its version), the mods folder,
  the BaseLib dependency (Steam Workshop or manual install) and MegaDot (only needed for `dotnet publish`).
  Exit code is 1 when any required item is missing so the script can gate CI or onboarding.

.EXAMPLE
  pwsh scripts/check-env.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$results = New-Object System.Collections.Generic.List[object]

function Add-Result([string]$Item, [bool]$Ok, [string]$Detail, [bool]$Required = $true) {
    $results.Add([pscustomobject]@{ Item = $Item; Status = $(if ($Ok) { 'OK' } elseif ($Required) { 'MISSING' } else { 'OPTIONAL' }); Detail = $Detail; Required = $Required; Ok = $Ok })
}

function Read-LocalProp([string]$Name) {
    # local.props is optional; only a plain <Name>value</Name> element is understood here
    $file = Join-Path $repoRoot 'local.props'
    if (-not (Test-Path $file)) { return $null }
    $match = [regex]::Match((Get-Content $file -Raw), "<$Name>\s*([^<]+?)\s*</$Name>")
    if ($match.Success) { return $match.Groups[1].Value }
    return $null
}

# .net sdk
$sdk = $null
try { $sdk = (& dotnet --list-sdks 2>$null) | Where-Object { $_ -match '^9\.' } | Select-Object -Last 1 } catch {}
Add-Result '.NET SDK 9.x' ([bool]$sdk) $(if ($sdk) { $sdk } else { 'install: winget install Microsoft.DotNet.SDK.9' })

# game install: registry, then steam library folders
$gamePath = Read-LocalProp 'Sts2Path'
if (-not $gamePath) {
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
    $gamePath = $candidates | Where-Object { $_ -and (Test-Path (Join-Path $_ 'release_info.json')) } | Select-Object -First 1
}
$gameOk = [bool]$gamePath -and (Test-Path (Join-Path $gamePath 'data_sts2_windows_x86_64\sts2.dll'))
$gameDetail = 'not found; set Sts2Path in local.props'
if ($gameOk) {
    $info = Get-Content (Join-Path $gamePath 'release_info.json') -Raw | ConvertFrom-Json
    $gameDetail = "$($info.version) ($($info.commit)) at $gamePath"
}
Add-Result 'Slay the Spire 2' $gameOk $gameDetail

# mods folder (created by the first build if absent)
if ($gameOk) {
    $modsPath = Read-LocalProp 'ModsPath'
    if (-not $modsPath) { $modsPath = Join-Path $gamePath 'mods' }
    Add-Result 'mods folder' (Test-Path $modsPath) $(if (Test-Path $modsPath) { $modsPath } else { "$modsPath (created on first build)" }) $false
}

# baselib: workshop item 3737335127, or a manual copy in mods/BaseLib
$baseLib = $null
if ($gameOk) {
    $workshop = Join-Path (Split-Path (Split-Path $gamePath -Parent) -Parent) 'workshop\content\2868840\3737335127\BaseLib\BaseLib.json'
    $manual = Join-Path $gamePath 'mods\BaseLib\BaseLib.json'
    $baseLib = @($workshop, $manual) | Where-Object { Test-Path $_ } | Select-Object -First 1
}
$baseLibDetail = 'subscribe on Steam Workshop (id 3737335127) or copy the release into <game>/mods/BaseLib'
if ($baseLib) { $baseLibDetail = "$((Get-Content $baseLib -Raw | ConvertFrom-Json).version) at $baseLib" }
Add-Result 'BaseLib (runtime dependency)' ([bool]$baseLib) $baseLibDetail

# megadot: local.props, env var, then the default used by Directory.Build.props
$godot = Read-LocalProp 'GodotPath'
if (-not $godot) { $godot = $env:GodotPath }
if (-not $godot) { $godot = Join-Path $env:LOCALAPPDATA 'Programs\MegaDot\MegaDot_v4.5.1-stable_mono_win64.exe' }
$godotOk = Test-Path $godot
$godotDetail = "$godot (needed only for dotnet publish; download from https://megadot.megacrit.com)"
if ($godotOk) {
    try { $godotDetail = "$((& $godot --version 2>$null | Select-Object -First 1)) at $godot" } catch { $godotDetail = $godot }
}
Add-Result 'MegaDot 4.5.1' $godotOk $godotDetail $false

# report
$results | Select-Object Item, Status, Detail | Format-Table -AutoSize -Wrap
$missing = $results | Where-Object { $_.Required -and -not $_.Ok }
if ($missing) { Write-Host "Missing required prerequisites: $($missing.Item -join ', ')" -ForegroundColor Red; exit 1 }
Write-Host 'All required prerequisites found. Run: dotnet build' -ForegroundColor Green

exit 0
