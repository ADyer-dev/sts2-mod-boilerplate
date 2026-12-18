# tests for update-decompiled.ps1: plain asserts, no pester, run with
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts/tests/test-update-decompiled.ps1
# exit 0 when every case passes, 1 otherwise.
$ErrorActionPreference = 'Stop'
$script:failed = 0

# records one assertion result and prints it
function Assert-True([bool]$cond, [string]$name) {
    if ($cond) { Write-Host "PASS: $name" } else { Write-Host "FAIL: $name"; $script:failed++ }
}

$target = Join-Path $PSScriptRoot '..\update-decompiled.ps1'
$ast = [System.Management.Automation.Language.Parser]::ParseFile($target, [ref]$null, [ref]$null)

# param defaults cannot use $PSScriptRoot under 5.1 -File: OutputRoot must have no default
$outParam = $ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'OutputRoot' }
Assert-True ($null -ne $outParam -and $null -eq $outParam.DefaultValue) 'OutputRoot has no param default'

# the wrapper sets roll-forward only while ilspycmd runs, then restores the prior value
$fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-Ilspy' }, $true)
Assert-True ($null -ne $fn) 'Invoke-Ilspy exists'
. ([scriptblock]::Create($fn.Extent.Text))
$script:seen = $null
function ilspycmd { $script:seen = $env:DOTNET_ROLL_FORWARD; 'noise' }

$env:DOTNET_ROLL_FORWARD = 'Minor'
Invoke-Ilspy -x
Assert-True ($script:seen -eq 'Major') 'ilspycmd sees DOTNET_ROLL_FORWARD=Major'
Assert-True ($env:DOTNET_ROLL_FORWARD -eq 'Minor') 'prior value restored'
Remove-Item Env:\DOTNET_ROLL_FORWARD
Invoke-Ilspy -x
Assert-True ($null -eq $env:DOTNET_ROLL_FORWARD) 'unset stays unset'

if ($script:failed -gt 0) { Write-Host "$script:failed failed"; exit 1 }
Write-Host 'all passed'
exit 0
