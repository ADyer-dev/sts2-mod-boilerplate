# tests for lib/steam-branch.ps1: plain asserts, no pester, run with
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/tests/test-steam-branch.ps1
# exit 0 when every case passes, 1 otherwise.
$ErrorActionPreference = 'Stop'
$script:failed = 0

# records one assertion result and prints it
function Assert-Equal($expected, $actual, [string]$name) {
    if ($expected -eq $actual) { Write-Host "PASS: $name" } else { Write-Host "FAIL: $name (expected '$expected', got '$actual')"; $script:failed++ }
}

. (Join-Path $PSScriptRoot '..\lib\steam-branch.ps1')

$root = Join-Path ([IO.Path]::GetTempPath()) ("sts2-branch-" + [guid]::NewGuid())
$game = Join-Path $root 'common\Slay the Spire 2'
New-Item -ItemType Directory -Force $game | Out-Null
try {
    # beta builds report their version as the branch, exactly like live builds
    $info = [pscustomobject]@{ version = 'v0.115.0'; branch = 'v0.115.0' }
    $acf = Join-Path $root 'appmanifest_2868840.acf'

    Assert-Equal 'main' (Get-ReferenceBranch $game $info) 'no steam record falls back to release_info'
    Set-Content $acf "`"UserConfig`"`n{`n`"BetaKey`" `"other`"`n}`n`"MountedConfig`"`n{`n`"BetaKey`" `"public-beta`"`n}"
    Assert-Equal 'public-beta' (Get-ReferenceBranch $game $info) 'mounted beta key names the branch'
    Set-Content $acf "`"MountedConfig`"`n{`n`"language`" `"english`"`n}"
    Assert-Equal 'main' (Get-ReferenceBranch $game $info) 'no beta key is the live branch'
    Set-Content (Join-Path $root 'branch.json') '{"beta":"public"}'
    Assert-Equal 'main' (Get-ReferenceBranch $root $info) 'fetched public copy is the live branch'
    Set-Content (Join-Path $root 'branch.json') '{"beta":"public-beta"}'
    Assert-Equal 'public-beta' (Get-ReferenceBranch $root $info) 'fetched beta copy keeps its name'
} finally { Remove-Item -Recurse -Force $root }

if ($script:failed -gt 0) { Write-Host "$script:failed failed"; exit 1 }
Write-Host 'all passed'
exit 0
