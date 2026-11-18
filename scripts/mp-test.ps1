<#
.SYNOPSIS
  Runs a local co-op test: one host and 1-3 clients of Slay the Spire 2 on this machine, linked over localhost.

.DESCRIPTION
  Uses the game's built-in developer switch `--fastmp`, which replaces the Steam lobby with an ENet connection
  on 127.0.0.1:33771, plus `--force-steam off`, which skips Steam so each copy saves under
  %APPDATA%\SlayTheSpire2\default\<clientId>\ instead of the real steam\<steamId>\ profiles.

  The copies run from a sandbox mirror of the install (hardlinks, so no extra disk space) with its own `mods`
  folder. The Steam install, its `mods` folder, Workshop content and the play saves are only ever read.
  Without Steam the game ignores Workshop subscriptions, so the mods the test needs are copied into the
  mirror's `mods` folder: BaseLib from the Workshop by default, plus any -ModPath folders.

  Every copy starts windowed (STS2_DEV_WINDOWED), placed side by side (-wpos), and logs to its own file under
  <SandboxDir>\logs so the play game's godot.log and the hooks that read it are untouched.

  Verified against game v0.111 decompiled code (NMainMenu.CheckCommandLineArgs, NJoinFriendScreen.FastMpJoin,
  NGame.InitializePlatform, UserDataPathProvider, ModManager.Initialize). Not an official API; a patch can
  rename or remove any of these switches.

.PARAMETER Clients
  Number of client copies, 1-3. Client ids are 1000, 2000, 3000 (the game's default test names); the host is 1.

.PARAMETER Mode
  fastmp host value: host_standard (character select), host_custom, host_daily, or load (resume the host's
  saved co-op run).

.PARAMETER ModPath
  Mod folders to install into the mirror, each containing <Id>.json (e.g. a build output folder). Copied
  fresh every run. To deploy straight into the mirror instead, build with
  `dotnet build -p:ModsPath="<SandboxDir>\game\mods\"` (ModsPath is the property in Sts2PathDiscovery.props
  and BoilerplateMod.csproj); run -Prepare first if the mirror does not exist yet.

.PARAMETER WorkshopId
  Workshop item ids whose mod folders are copied into the mirror. Default: BaseLib (3737335127).

.PARAMETER GameDir
  Steam install of the game. Default: <SteamPath>\steamapps\common\Slay the Spire 2 from the registry.

.PARAMETER SandboxDir
  Root of the mirror and logs. Default: %LOCALAPPDATA%\sts2-mp-test.

.PARAMETER Prepare
  Build or refresh the mirror and its mods, print the paths, and exit without launching.

.PARAMETER VerifySeconds
  Seconds to wait for every copy to log mod initialization before reporting. 0 skips the check.

.PARAMETER Park
  Place every window past the right edge of all monitors at 1920x1080, one column per copy, and lift the
  30 fps background cap. Parked windows keep drawing (unlike minimized ones), so unattended screenshots work.
  Bring them on-screen with scripts/mp-windows.ps1 -Show (no focus change) and back with -Park.

.EXAMPLE
  pwsh scripts/mp-test.ps1
  pwsh scripts/mp-test.ps1 -Clients 2 -ModPath C:\src\MyMod\dist\MyMod
  pwsh scripts/mp-test.ps1 -Prepare
  powershell -File scripts/mp-test.ps1 -Clients 3 -Park   # unattended: windows off-screen, still drawing
  dotnet build -p:ModsPath="$env:LOCALAPPDATA\sts2-mp-test\game\mods\"   # deploy a build into the mirror, not the live mods folder
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 3)][int]$Clients = 1,
    [ValidateSet('host_standard', 'host_custom', 'host_daily', 'load')][string]$Mode = 'host_standard',
    [string[]]$ModPath = @(),
    [string[]]$WorkshopId = @('3737335127'),
    [string]$GameDir = '',
    [string]$SandboxDir = (Join-Path $env:LOCALAPPDATA 'sts2-mp-test'),
    [switch]$Prepare,
    [int]$VerifySeconds = 90,
    [switch]$Park
)

$ErrorActionPreference = 'Stop'
$exeName = 'SlayTheSpire2.exe'
$appId = '2868840'
# marker that proves a folder is a mirror this script made; nothing is deleted without it
$stampName = '.sts2-mp-test-mirror'

# --- resolve paths -------------------------------------------------------------------------------------------

if (-not $GameDir) {
    $steamPath = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
    $GameDir = Join-Path $steamPath 'steamapps\common\Slay the Spire 2'
}
$GameDir = (Resolve-Path $GameDir).Path
if (-not (Test-Path (Join-Path $GameDir $exeName))) { throw "$exeName not found in $GameDir; pass -GameDir" }
# workshop content sits beside common\ in the same steam library
$workshopRoot = Join-Path (Split-Path (Split-Path $GameDir)) "workshop\content\$appId"

$mirror = Join-Path $SandboxDir 'game'
# trailing separator so a sibling like game2\ never matches the mirror prefix
$mirrorPrefix = $mirror.TrimEnd('\') + '\'
$port = 33771
$logDir = Join-Path $SandboxDir 'logs'
$userData = Join-Path $env:APPDATA 'SlayTheSpire2\default'
. (Join-Path $PSScriptRoot 'lib\mute-settings.ps1')
. (Join-Path $PSScriptRoot 'lib\park-windows.ps1')

# --- refuse to stack on a running test ---------------------------------------------------------------------

# only copies started from the mirror count; the play game (steam install) is never inspected or touched
$running = @(Get-Process -Name 'SlayTheSpire2' -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and $_.Path.StartsWith($mirrorPrefix, [StringComparison]::OrdinalIgnoreCase) })
if ($running.Count -gt 0) {
    Write-Host "A local co-op test is already running (pid $($running.Id -join ',')). Close those windows first." -ForegroundColor Yellow
    exit 1
}

# --- mirror the install ------------------------------------------------------------------------------------

# a game patch changes release_info.json and the exe; either one invalidates the mirror
function Get-InstallStamp {
    $exe = Get-Item (Join-Path $GameDir $exeName)
    $info = Get-Content -Raw (Join-Path $GameDir 'release_info.json')
    return "$($exe.Length)|$($exe.LastWriteTimeUtc.Ticks)|$($info.Trim())"
}

$stamp = Get-InstallStamp
$stampPath = Join-Path $mirror $stampName
$current = $null
if (Test-Path $stampPath) { $current = Get-Content -Raw $stampPath }

if ($current -ne $stamp) {
    if (Test-Path $mirror) {
        if (-not (Test-Path $stampPath)) { throw "$mirror exists but has no $stampName marker; refusing to delete it" }
        Write-Host 'Install changed since the last mirror; rebuilding it.'
        # removes hardlinks only; the steam install keeps its data
        Remove-Item -Recurse -Force $mirror
    }
    New-Item -ItemType Directory -Force $mirror | Out-Null
    # mark the folder before linking anything: an interrupted build then mismatches the stamp and is rebuilt
    # next run instead of tripping the no-marker refusal
    Set-Content -NoNewline -Path $stampPath -Value 'building'
    $copied = 0
    Get-ChildItem -Recurse -File $GameDir | Where-Object {
        # the install's own mods folder stays out; the mirror gets its own
        -not $_.FullName.StartsWith((Join-Path $GameDir 'mods\'), [StringComparison]::OrdinalIgnoreCase)
    } | ForEach-Object {
        $dest = Join-Path $mirror $_.FullName.Substring($GameDir.Length).TrimStart('\')
        New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
        try {
            New-Item -ItemType HardLink -Path $dest -Target $_.FullName | Out-Null
        } catch {
            # hardlinks need the same ntfs volume; a full copy (~3 GB) still works
            Copy-Item $_.FullName $dest
            $copied++
        }
    }
    if ($copied -gt 0) { Write-Host "$copied files were copied instead of hardlinked (different volume?)." -ForegroundColor Yellow }
    Set-Content -NoNewline -Path $stampPath -Value $stamp
    Write-Host "Mirror ready: $mirror"
}

# --- install mods into the mirror --------------------------------------------------------------------------

$modsDir = Join-Path $mirror 'mods'
New-Item -ItemType Directory -Force $modsDir | Out-Null

# copy one mod folder in, replacing an older copy of the same folder; other folders in mods\ are left alone
# so a build deployed with -p:ModsPath survives
function Install-Mod([string]$source) {
    if (-not (Get-ChildItem -File -Filter '*.json' $source -ErrorAction SilentlyContinue)) {
        throw "$source has no manifest (*.json); pass the folder that holds <Id>.json"
    }
    $dest = Join-Path $modsDir (Split-Path -Leaf $source)
    # a build deployed straight into the mirror is already in place; removing dest would delete the source
    if ($source.TrimEnd('\') -ieq $dest.TrimEnd('\')) {
        Write-Host "  mod: $(Split-Path -Leaf $source)  (already in the mirror)"
        return
    }
    if (Test-Path $dest) { Remove-Item -Recurse -Force $dest }
    Copy-Item -Recurse $source $dest
    Write-Host "  mod: $(Split-Path -Leaf $source)  <- $source"
}

Write-Host 'Mods:'
foreach ($id in $WorkshopId) {
    $item = Join-Path $workshopRoot $id
    if (-not (Test-Path $item)) { throw "Workshop item $id not found at $item; subscribe to it in Steam first" }
    # a workshop item holds one folder per mod
    Get-ChildItem -Directory $item | ForEach-Object { Install-Mod $_.FullName }
}
foreach ($p in $ModPath) { Install-Mod (Resolve-Path $p).Path }
# everything in mods\ counts, including builds deployed there with -p:ModsPath
$installedMods = @(Get-ChildItem -Directory $modsDir).Count

if ($Prepare) {
    Write-Host "Prepared. Mirror: $mirror  Mods: $modsDir  Logs: $logDir"
    exit 0
}

# --- launch ------------------------------------------------------------------------------------------------

New-Item -ItemType Directory -Force $logDir | Out-Null
Add-Type -AssemblyName System.Windows.Forms
$screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
# windows tile left to right; -wpos is relative to the window's screen
$step = [int]($screen.Width / ($Clients + 1))

$exe = Join-Path $mirror $exeName
# windowed regardless of the copy's saved display setting
$env:STS2_DEV_WINDOWED = '1'

$instances = @(@{ Name = 'host'; Id = 1; Args = @('--fastmp', $Mode) })
for ($i = 1; $i -le $Clients; $i++) {
    $instances += @{ Name = "client$i"; Id = $i * 1000; Args = @('--fastmp', 'join', '--clientId', "$($i * 1000)") }
}

# udp owners of the fastmp port; empty when nothing listens
function Get-PortOwners {
    return @(Get-NetUDPEndpoint -LocalPort $port -ErrorAction SilentlyContinue | ForEach-Object { $_.OwningProcess })
}

# a second host could not bind, and clients would join whoever already holds the port
$owners = Get-PortOwners
if ($owners.Count -gt 0) {
    Write-Host "UDP port $port is already in use (pid $($owners -join ',')). Close that host first." -ForegroundColor Yellow
    exit 1
}

$firstRun = @()
$slot = 0
foreach ($inst in $instances) {
    $log = Join-Path $logDir "$($inst.Name).log"
    if (Test-Path $log) { Remove-Item -Force $log }
    $inst.Log = $log
    # the host needs no clientId: the null platform defaults to player id 1
    $settings = Join-Path $userData "$($inst.Id)\settings.save"
    $x = $slot * $step
    if ($Park) {
        # off every monitor, never minimized: godot keeps drawing, so screenshots stay real
        $x = Get-ParkX ([System.Windows.Forms.SystemInformation]::VirtualScreen) $slot $ParkedWindowSize.Width
        Set-ParkedWindowSize $settings | Out-Null
        Set-BackgroundFpsUnlimited $settings | Out-Null
    }
    $argList = @('--force-steam', 'off') + $inst.Args + @('--log-file', "`"$log`"", '-wpos', "$x", '0')
    # test copies launch silent; a copy's very first run has no settings yet and uses the game default
    Set-MasterVolumeMuted $settings | Out-Null
    $proc = Start-Process -FilePath $exe -WorkingDirectory $mirror -ArgumentList $argList -PassThru
    Write-Host "Started $($inst.Name) (player id $($inst.Id)), log: $log"
    if (-not (Test-Path $settings)) { $firstRun += $inst.Name }
    $slot++
    if ($inst.Id -eq 1) {
        # clients may only start once the host listens; load time varies with disk cache and machine speed
        $listenDeadline = (Get-Date).AddSeconds(90)
        while (-not ((Get-PortOwners) -contains $proc.Id)) {
            if ($proc.HasExited -or (Get-Date) -gt $listenDeadline) {
                Write-Host "Host never listened on UDP $port; clients not started. See $log" -ForegroundColor Red
                exit 2
            }
            Start-Sleep -Milliseconds 500
        }
        Write-Host "Host listening on UDP $port."
    }
}

if ($firstRun.Count -gt 0) {
    Write-Host ''
    Write-Host "First run for: $($firstRun -join ', '). The game loads no mods until each copy accepts the mod warning:" -ForegroundColor Yellow
    Write-Host '  open Mods on its main menu, accept, close all copies, and run this script again. Once per copy.' -ForegroundColor Yellow
    if ($Park) { Write-Host '  The windows are parked off-screen: run scripts/mp-windows.ps1 -Show to reach them.' -ForegroundColor Yellow }
}

# --- verify ------------------------------------------------------------------------------------------------

if ($VerifySeconds -le 0) { exit 0 }
Write-Host ''
Write-Host "Waiting up to $VerifySeconds s for mod initialization..."
$deadline = (Get-Date).AddSeconds($VerifySeconds)
do {
    Start-Sleep -Seconds 3
    $pending = @($instances | Where-Object {
        -not ((Test-Path $_.Log) -and (Select-String -Quiet -Path $_.Log -Pattern 'RUNNING MODDED|Finished mod initialization|Skipping loading mod'))
    })
} while ($pending.Count -gt 0 -and (Get-Date) -lt $deadline)

$failed = $false
foreach ($inst in $instances) {
    if (-not (Test-Path $inst.Log)) { Write-Host "$($inst.Name): no log yet" -ForegroundColor Red; $failed = $true; continue }
    $loaded = @(Select-String -Path $inst.Log -Pattern "Finished mod initialization for '([^']+)'" | ForEach-Object { $_.Matches[0].Groups[1].Value })
    $skipped = @(Select-String -Path $inst.Log -Pattern 'user has not yet seen the mods warning')
    $errors = @(Select-String -Path $inst.Log -Pattern '\[ERROR\]')
    $color = 'Green'
    # zero loaded mods is only a failure when this run installed some
    $missing = ($installedMods -gt 0 -and $loaded.Count -eq 0)
    if ($errors.Count -gt 0 -or $skipped.Count -gt 0 -or $missing) { $color = 'Yellow'; $failed = $true }
    Write-Host ("{0,-8} loaded: {1}  skipped (no consent): {2}  [ERROR] lines: {3}" -f $inst.Name, ($loaded -join ', '), $skipped.Count, $errors.Count) -ForegroundColor $color
}
if ($failed) { exit 2 }
exit 0
