<#
.SYNOPSIS
  Decompiles the installed Slay the Spire 2 (and BaseLib) into a local, git-tracked reference folder, one commit per game version.

.DESCRIPTION
  Reads <game>/release_info.json to learn the version and Steam branch, decompiles sts2.dll with ilspycmd into
  <OutputRoot>/<branch>/sts2/ and BaseLib.dll into <OutputRoot>/<branch>/baselib/, then commits the result in a
  local git repository tagged with the version. Re-run after every game patch or after switching Steam branches;
  `git diff <old tag> <new tag>` then shows exactly what changed in the game.

  The output is Mega Crit's copyrighted code for private reference only. The repository is created with no remote
  and its README says so; never push it anywhere.

.PARAMETER OutputRoot
  Folder for the reference repository. Default: <this repo>/../decompiled (resolved after param(), because
  $PSScriptRoot is empty inside param defaults under windows powershell 5.1 with -File).

.PARAMETER GamePath
  Game root override. Default: auto-detected like the build does. A folder outside a Steam library (a second branch
  fetched with SteamCMD) works too: BaseLib is then taken from the Steam install's Workshop item, since the
  Workshop copy is the same for every branch.

.PARAMETER BaseLibDll
  BaseLib.dll override. Default: the Workshop item next to the game (or next to the auto-detected Steam install
  when -GamePath points elsewhere), then <game>/mods/BaseLib/BaseLib.dll.

.PARAMETER Force
  Decompile even when the current version is already committed.

.EXAMPLE
  pwsh scripts/update-decompiled.ps1
#>
[CmdletBinding()]
param(
    [string]$OutputRoot,
    [string]$GamePath,
    [string]$BaseLibDll,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

if (-not $OutputRoot) { $OutputRoot = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'decompiled' }

function Invoke-Ilspy {
    # ilspycmd targets .net 8; roll forward so a machine with only newer runtimes can run it. env var restored afterwards
    $previous = $env:DOTNET_ROLL_FORWARD
    $env:DOTNET_ROLL_FORWARD = 'Major'
    try { & ilspycmd @args | Out-Null } finally {
        if ($null -eq $previous) { Remove-Item Env:\DOTNET_ROLL_FORWARD -ErrorAction SilentlyContinue } else { $env:DOTNET_ROLL_FORWARD = $previous }
    }
}

function Invoke-Git {
    # git writes progress and warnings to stderr; windows powershell 5.1 would treat that as an error under 'Stop'
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & git -c core.autocrlf=false -c core.safecrlf=false @args 2>&1 | Where-Object { $_ -is [string] } } finally { $ErrorActionPreference = $previous }
    if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed with exit code $LASTEXITCODE" }
}

function Find-Game {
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
    return $candidates | Where-Object { $_ -and (Test-Path (Join-Path $_ 'release_info.json')) } | Select-Object -First 1
}

if (-not (Get-Command ilspycmd -ErrorAction SilentlyContinue)) {
    throw 'ilspycmd not found. Install with: dotnet tool install -g ilspycmd --version 9.1.0.7988'
}
if (-not $GamePath) { $GamePath = Find-Game }
if (-not $GamePath) { throw 'Slay the Spire 2 not found; pass -GamePath.' }

$info = Get-Content (Join-Path $GamePath 'release_info.json') -Raw | ConvertFrom-Json
$version = $info.version
# steam's default branch reports its own version tag as the branch name; anything else is a beta branch
$branch = if ($info.branch -eq $version -or -not $info.branch) { 'main' } else { ($info.branch -replace '[^A-Za-z0-9_.-]', '_') }
$dataDir = Join-Path $GamePath 'data_sts2_windows_x86_64'
$sts2Dll = Join-Path $dataDir 'sts2.dll'
if (-not (Test-Path $sts2Dll)) { throw "sts2.dll not found in $dataDir" }

# baselib comes from the workshop item beside whichever steam library holds the game. a -GamePath outside any
# library (a branch fetched by steamcmd into its own folder) has no workshop beside it, so the auto-detected steam
# install's library is searched as well; the workshop copy is branch-independent
$candidates = @()
if ($BaseLibDll) { $candidates += $BaseLibDll }
foreach ($game in @($GamePath, (Find-Game)) | Where-Object { $_ } | Select-Object -Unique) {
    $steamRoot = Split-Path (Split-Path $game -Parent) -Parent
    $candidates += Join-Path $steamRoot 'workshop\content\2868840\3737335127\BaseLib\BaseLib.dll'
}
$candidates += Join-Path $GamePath 'mods\BaseLib\BaseLib.dll'
$baseLibDll = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $baseLibDll) { Write-Warning 'BaseLib.dll not found (Workshop item 3737335127 or <game>/mods/BaseLib); only sts2 will be decompiled. Pass -BaseLibDll to point at one.' }

# local-only repository
if (-not (Test-Path (Join-Path $OutputRoot '.git'))) {
    New-Item -ItemType Directory -Force $OutputRoot | Out-Null
    Invoke-Git -C $OutputRoot init -q -b main
    @"
# Decompiled Slay the Spire 2 reference

Generated by scripts/update-decompiled.ps1 from the installed game. One folder per Steam branch, one commit and
tag per game version. This is Mega Crit's copyrighted code for private reading only: this repository has no remote
and must never be pushed, published, or copied into a mod.
"@ | Set-Content (Join-Path $OutputRoot 'README.md') -Encoding UTF8
    '.DS_Store' | Set-Content (Join-Path $OutputRoot '.gitignore') -Encoding UTF8
    Invoke-Git -C $OutputRoot add -A
    Invoke-Git -C $OutputRoot -c user.email=local@localhost -c user.name=decompiler commit -q -m 'Initialize local decompiled reference'
}

$tag = "$branch-$version"
if (-not $Force -and (Invoke-Git -C $OutputRoot tag -l $tag)) {
    Write-Host "$tag already decompiled at $OutputRoot; use -Force to redo." -ForegroundColor Yellow
    exit 0
}

$branchDir = Join-Path $OutputRoot $branch
$sts2Out = Join-Path $branchDir 'sts2'
$baseLibOut = Join-Path $branchDir 'baselib'

Write-Host "Decompiling sts2.dll $version ($branch) -> $sts2Out"
if (Test-Path $sts2Out) { Remove-Item $sts2Out -Recurse -Force }
New-Item -ItemType Directory -Force $sts2Out | Out-Null
Invoke-Ilspy --disable-updatecheck -p -o $sts2Out $sts2Dll
if ($LASTEXITCODE -ne 0) { throw "ilspycmd failed on sts2.dll (exit $LASTEXITCODE)" }
Copy-Item (Join-Path $GamePath 'release_info.json') (Join-Path $branchDir 'release_info.json')
Copy-Item (Join-Path $dataDir 'sts2.runtimeconfig.json') (Join-Path $branchDir 'sts2.runtimeconfig.json')

$baseLibVersion = 'absent'
if ($baseLibDll) {
    $baseLibVersion = (Get-Content (Join-Path (Split-Path $baseLibDll) 'BaseLib.json') -Raw | ConvertFrom-Json).version
    Write-Host "Decompiling BaseLib $baseLibVersion -> $baseLibOut"
    if (Test-Path $baseLibOut) { Remove-Item $baseLibOut -Recurse -Force }
    New-Item -ItemType Directory -Force $baseLibOut | Out-Null
    Invoke-Ilspy --disable-updatecheck -p -o $baseLibOut $baseLibDll
    if ($LASTEXITCODE -ne 0) { throw "ilspycmd failed on BaseLib.dll (exit $LASTEXITCODE)" }
}

Invoke-Git -C $OutputRoot add -A
Invoke-Git -C $OutputRoot -c user.email=local@localhost -c user.name=decompiler commit -q -m "sts2 $version ($branch, commit $($info.commit)) + BaseLib $baseLibVersion"
Invoke-Git -C $OutputRoot tag -f $tag | Out-Null
Write-Host "Committed and tagged $tag in $OutputRoot" -ForegroundColor Green
Write-Host "Diff against the previous version with: git -C `"$OutputRoot`" diff <previous tag> $tag --stat"
