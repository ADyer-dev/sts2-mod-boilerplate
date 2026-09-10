<#
.SYNOPSIS
  Builds a distributable copy of the mod: a zip for manual installs and a Steam Workshop uploader workspace.

.DESCRIPTION
  Runs `dotnet publish` into dist/mods/<ModId>/ (never into the live game folder), then produces:
    dist/<ModId>-<version>.zip          extract into the game root; contains mods/<ModId>/{.dll,.json,.pck}
    dist/workshop/<ModId>/              ready for Mega Crit's ModUploader: content/, workshop.json, image.png, README.md
  The version and metadata come from the manifest so the two never drift.

.PARAMETER Configuration
  Build configuration passed to dotnet publish. Default: Release.

.PARAMETER IncludeSymbols
  Keep the .pdb in the package. Off by default; portable stack traces still work without it.

.EXAMPLE
  pwsh scripts/package-release.ps1
#>
[CmdletBinding()]
param(
    [string]$Configuration = 'Release',
    [switch]$IncludeSymbols
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$csproj = Get-ChildItem $repoRoot -Filter '*.csproj' | Select-Object -First 1
$modId = [System.IO.Path]::GetFileNameWithoutExtension($csproj.Name)
$manifestPath = Join-Path $repoRoot "$modId.json"
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
$version = ($manifest.version -replace '^v', '')

$dist = Join-Path $repoRoot 'dist'
$stageMods = Join-Path $dist 'mods'
$stageMod = Join-Path $stageMods $modId
if (Test-Path $stageMod) { Remove-Item $stageMod -Recurse -Force }
New-Item -ItemType Directory -Force $stageMod | Out-Null
Set-Content (Join-Path $dist ".gdignore") "" -NoNewline

# publish straight into the staging folder; the csproj exports the .pck next to the .dll
Push-Location $repoRoot
try {
    & dotnet publish $csproj.FullName -c $Configuration -p:ModsPath="$stageMods/" --nologo
    if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed with exit code $LASTEXITCODE" }
} finally { Pop-Location }

if (-not $IncludeSymbols) { Get-ChildItem $stageMod -Filter '*.pdb' | Remove-Item -Force }

# sanity check: every payload the manifest promises must exist
foreach ($pair in @(@{ Flag = $manifest.has_dll; File = "$modId.dll" }, @{ Flag = $manifest.has_pck; File = "$modId.pck" }, @{ Flag = $true; File = "$modId.json" })) {
    if ($pair.Flag -and -not (Test-Path (Join-Path $stageMod $pair.File))) { throw "Manifest declares $($pair.File) but it was not produced." }
}

# zip for manual installation
$zipPath = Join-Path $dist "$modId-$version.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
$readme = Join-Path $dist 'README.txt'
@"
$($manifest.name) $($manifest.version) by $($manifest.author)

Install: extract the 'mods' folder into your Slay the Spire 2 game root so you end up with
  <game>/mods/$modId/$modId.json  (Windows/Linux)
  SlayTheSpire2.app/Contents/MacOS/mods/$modId/  (macOS)
Requires: Slay the Spire 2 $($manifest.min_game_version)+ and the dependencies listed in $modId.json.
Enable or disable under Settings -> Mod Settings.
"@ | Set-Content $readme -Encoding UTF8
Compress-Archive -Path $stageMods, $readme -DestinationPath $zipPath
Remove-Item $readme

# steam workshop uploader workspace (https://github.com/megacrit/sts2-mod-uploader)
$workshop = Join-Path $dist "workshop\$modId"
if (Test-Path $workshop) { Remove-Item $workshop -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $workshop "content\$modId") | Out-Null
Copy-Item (Join-Path $stageMod '*') (Join-Path $workshop "content\$modId") -Recurse
# workshop.json dependencies are numeric steam workshop item ids (ulong[]), not manifest ids; the uploader rejects
# strings. known ids are mapped here; anything else must be added by hand and is called out in the readme
$knownWorkshopIds = @{ 'BaseLib' = 3737335127 }
$dependencies = @(); $unmappedDependencies = @()
foreach ($dep in @($manifest.dependencies)) {
    if ($knownWorkshopIds.ContainsKey($dep.id)) { $dependencies += $knownWorkshopIds[$dep.id] } else { $unmappedDependencies += $dep.id }
}
[ordered]@{
    title              = $manifest.name
    description        = $manifest.description
    visibility         = 'private'
    changeNote         = "Version $($manifest.version)"
    tags               = @()
    dependencies       = $dependencies
    contentDescriptors = @()
} | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $workshop 'workshop.json') -Encoding UTF8
Copy-Item (Join-Path $repoRoot "$modId\mod_image.png") (Join-Path $workshop 'image.png')
@"
Workshop workspace for $($manifest.name).
1. Review workshop.json (set visibility to public when ready; dependencies lists numeric workshop item ids of required mods).$(if ($unmappedDependencies) { "`n   Add the workshop item ids for: $($unmappedDependencies -join ', ') (manifest ids cannot be used there)." })
2. Replace image.png with a preview under 1 MB if desired.
3. From the ModUploader folder run: ModUploader.exe upload -w "$workshop"
Updates: rerun this script, then the same upload command; mod_id.txt keeps the workshop id.
"@ | Set-Content (Join-Path $workshop 'README.md') -Encoding UTF8

Write-Host "Package: $zipPath" -ForegroundColor Green
Write-Host "Workshop workspace: $workshop" -ForegroundColor Green
