<#
.SYNOPSIS
  Builds a distributable copy of the mod: a zip for manual installs and a Steam Workshop uploader workspace.

.DESCRIPTION
  Runs `dotnet publish` into dist/mods/<ModId>/ (never into the live game folder), then produces:
    dist/<ModId>-<version>.zip          extract into the game root; contains mods/<ModId>/{.dll,.json,.pck}
    dist/workshop/<ModId>/              ready for Mega Crit's ModUploader: content/, workshop.json, image.png, README.md
  The version and metadata come from the manifest so the two never drift.

  The Workshop listing is taken from a committed workshop/ folder in the repo when it exists:
    workshop/workshop.json   title, description, visibility, tags, dependencies (numeric Workshop item ids),
                             contentDescriptors, minBranch, maxBranch; each key overrides the manifest-derived default
    workshop/mod_id.txt      the published item id; copied into the workspace so an upload updates that item
  Without the folder the manifest name and description are used, dependencies are mapped from known manifest ids
  (BaseLib), and the item stays private. The sts2-dev-mcp workshop_* tools call this script with -RepoRoot.

.PARAMETER Configuration
  Build configuration passed to dotnet publish. Default: Release.

.PARAMETER IncludeSymbols
  Keep the .pdb in the package. Off by default; portable stack traces still work without it.

.PARAMETER ChangeNote
  Text for workshop.json changeNote in the uploader workspace. Overrides a changeNote in the committed listing.
  Default: "Version <manifest version>".

.PARAMETER RepoRoot
  Mod repo to package. Default: the parent of this script's folder, so a copy inside a mod repo needs no argument
  and the boilerplate's copy can package any sibling repo.

.NOTES
  Runs under Windows PowerShell 5.1 and pwsh alike. Exits non-zero when the build, the manifest check or the
  listing fails; the uploader workspace is only written after the package is complete.

.EXAMPLE
  pwsh scripts/package-release.ps1
  pwsh scripts/package-release.ps1 -ChangeNote "v0.3.0: shared color picker" -RepoRoot ..\sts2-draw-the-spire
#>
[CmdletBinding()]
param(
    [string]$Configuration = 'Release',
    [switch]$IncludeSymbols,
    [string]$ChangeNote,
    [string]$RepoRoot
)

$ErrorActionPreference = 'Stop'
$repoRoot = if ($RepoRoot) { (Resolve-Path $RepoRoot).Path } else { Split-Path -Parent $PSScriptRoot }
$csproj = Get-ChildItem $repoRoot -Filter '*.csproj' | Select-Object -First 1
if (-not $csproj) { throw "No .csproj at the top of $repoRoot; is this a mod repo?" }
$modId = [System.IO.Path]::GetFileNameWithoutExtension($csproj.Name)
$manifestPath = Join-Path $repoRoot "$modId.json"
if (-not (Test-Path $manifestPath)) { throw "Manifest $manifestPath not found; the manifest must be named after the csproj." }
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
$listing = [ordered]@{
    title              = $manifest.name
    description        = $manifest.description
    visibility         = 'private'
    changeNote         = "Version $($manifest.version)"
    tags               = @()
    dependencies       = $dependencies
    contentDescriptors = @()
}

# a committed workshop/workshop.json overrides the defaults key by key; only keys the uploader knows are copied, and
# dependencies from the file replace the manifest mapping so hand-added ids are kept
$listingPath = Join-Path $repoRoot 'workshop\workshop.json'
$listingSource = 'manifest'
if (Test-Path $listingPath) {
    $listingSource = 'workshop/workshop.json'
    try { $committed = Get-Content $listingPath -Raw | ConvertFrom-Json } catch { throw "workshop/workshop.json is not valid json: $($_.Exception.Message)" }
    foreach ($key in @('title', 'description', 'visibility', 'changeNote', 'tags', 'dependencies', 'contentDescriptors', 'minBranch', 'maxBranch')) {
        if ($null -ne $committed.$key) { $listing[$key] = $committed.$key }
    }
    $unmappedDependencies = @()
}
if ($PSBoundParameters.ContainsKey('ChangeNote') -and $ChangeNote) { $listing['changeNote'] = $ChangeNote }

# the published item id lives in workshop/mod_id.txt; the uploader reads the same file name from the workspace
$itemIdPath = Join-Path $repoRoot 'workshop\mod_id.txt'
$itemId = 0
if (Test-Path $itemIdPath) {
    $raw = (Get-Content $itemIdPath -Raw).Trim()
    if ($raw -notmatch '^\d+$') { throw "workshop/mod_id.txt must hold one numeric workshop item id, got '$raw'." }
    $itemId = [uint64]$raw
}

# ConvertTo-Json turns a one-element array into a scalar in 5.1; the uploader wants arrays, so force them
foreach ($key in @('tags', 'dependencies', 'contentDescriptors')) { $listing[$key] = @($listing[$key]) }
$listingJson = $listing | ConvertTo-Json -Depth 4
foreach ($key in @('tags', 'dependencies', 'contentDescriptors')) {
    $listingJson = $listingJson -replace ('"' + $key + '":\s*("[^"]*"|\d+)'), ('"' + $key + '": [$1]')
}
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText((Join-Path $workshop 'workshop.json'), $listingJson, $utf8)
if ($itemId -gt 0) { [System.IO.File]::WriteAllText((Join-Path $workshop 'mod_id.txt'), "$itemId", $utf8) }
Copy-Item (Join-Path $repoRoot "$modId\mod_image.png") (Join-Path $workshop 'image.png')
@"
Workshop workspace for $($manifest.name). Listing source: $listingSource.
1. Review workshop.json (set visibility to public when ready; dependencies lists numeric workshop item ids of required mods).$(if ($unmappedDependencies) { "`n   Add the workshop item ids for: $($unmappedDependencies -join ', ') (manifest ids cannot be used there)." })$(if ($itemId -gt 0) { "`n   mod_id.txt carries item $itemId from the repo's workshop/mod_id.txt, so the upload updates that item." } else { "`n   First upload: afterwards copy mod_id.txt into the repo's workshop/ folder so later uploads update the item." })
2. Replace image.png with a preview under 1 MB if desired.
3. From the ModUploader folder run: ModUploader.exe upload -w "$workshop"
Updates: rerun this script, then the same upload command; mod_id.txt keeps the workshop id.
"@ | Set-Content (Join-Path $workshop 'README.md') -Encoding UTF8

Write-Host "Package: $zipPath" -ForegroundColor Green
Write-Host "Workshop workspace: $workshop" -ForegroundColor Green
