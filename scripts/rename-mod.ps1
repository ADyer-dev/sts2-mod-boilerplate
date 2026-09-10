<#
.SYNOPSIS
  Renames the boilerplate mod id everywhere it matters, in one step.

.DESCRIPTION
  The mod id appears in four places that must agree: the manifest "id", the resource folder name,
  the C# root namespace, and the project/assembly name. This script rewrites all of them plus the
  upper-case form used in localization keys (BOILERPLATEMOD-...) and the display name.
  Run it once, immediately after cloning, before adding your own content.

.PARAMETER NewId
  New mod id. Single PascalCase word, letters and digits only, starting with a letter (e.g. MyCoolMod).

.PARAMETER Author
  Optional author name written into the manifest.

.PARAMETER DisplayName
  Optional display name for the manifest "name"; defaults to the id split on capitals ("My Cool Mod").

.PARAMETER OldId
  The id currently in use. Defaults to BoilerplateMod; pass your current id to rename an already renamed mod.

.PARAMETER OldDisplayName
  The display name currently in the manifest. Defaults to the old id split on capitals.

.EXAMPLE
  pwsh scripts/rename-mod.ps1 -NewId MyCoolMod -Author "Jane"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$NewId,
    [string]$Author,
    [string]$DisplayName,
    [string]$OldId = 'BoilerplateMod',
    [string]$OldDisplayName
)

$ErrorActionPreference = 'Stop'
$oldId = $OldId
if (-not $OldDisplayName) { $OldDisplayName = ($oldId -creplace '([a-z0-9])([A-Z])', '$1 $2') }
$oldDisplay = $OldDisplayName

if ($NewId -notmatch '^[A-Z][A-Za-z0-9]*$') { throw "NewId must be a single PascalCase word (letters and digits, starting with a capital), got '$NewId'." }
if ($NewId -eq $oldId) { throw 'NewId is already the current id.' }
if (-not $DisplayName) { $DisplayName = ($NewId -creplace '([a-z0-9])([A-Z])', '$1 $2') }

$repoRoot = Split-Path -Parent $PSScriptRoot
$skipDirs = @('.git', '.godot', 'bin', 'obj', 'dist', 'publish')
$textExtensions = @('.cs', '.csproj', '.sln', '.json', '.props', '.godot', '.cfg', '.md', '.ps1', '.sh', '.yml', '.yaml', '.example', '.editorconfig')

$files = Get-ChildItem -Path $repoRoot -Recurse -File | Where-Object {
    $rel = $_.FullName.Substring($repoRoot.Length)
    -not ($skipDirs | Where-Object { $rel -match "[\\/]$([regex]::Escape($_))[\\/]" }) -and
    ($textExtensions -contains $_.Extension -or $_.Name -eq '.editorconfig')
}

$changed = 0
foreach ($file in $files) {
    $content = Get-Content $file.FullName -Raw -Encoding UTF8
    $updated = $content.Replace($oldId.ToUpperInvariant(), $NewId.ToUpperInvariant()).Replace($oldId, $NewId).Replace($oldDisplay, $DisplayName)
    if ($updated -ne $content) {
        [System.IO.File]::WriteAllText($file.FullName, $updated, (New-Object System.Text.UTF8Encoding($false)))
        $changed++
    }
}

# rename the files and the resource folder that carry the id
foreach ($name in @("$oldId.csproj", "$oldId.json", "$oldId.sln")) {
    $path = Join-Path $repoRoot $name
    if (Test-Path $path) { Rename-Item $path ($name.Replace($oldId, $NewId)) }
}
$resourceDir = Join-Path $repoRoot $oldId
if (Test-Path $resourceDir) { Rename-Item $resourceDir $NewId }

if ($Author) {
    $manifest = Join-Path $repoRoot "$NewId.json"
    $json = Get-Content $manifest -Raw -Encoding UTF8
    $json = [regex]::Replace($json, '"author":\s*"[^"]*"', "`"author`": `"$Author`"")
    [System.IO.File]::WriteAllText($manifest, $json, (New-Object System.Text.UTF8Encoding($false)))
}

Write-Host "Renamed $oldId -> $NewId in $changed file(s)." -ForegroundColor Green
Write-Host 'Next: delete the .godot folder if it exists, then run `dotnet build`.'
Write-Host 'Reminder: model ids and localization keys are now prefixed with ' -NoNewline; Write-Host "$($NewId.ToUpperInvariant())-" -ForegroundColor Cyan
