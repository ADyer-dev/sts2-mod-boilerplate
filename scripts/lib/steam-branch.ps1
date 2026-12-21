# names the steam branch of a game folder. dot-source it; used by update-decompiled.ps1 and sts2-dev-mcp.
# release_info.json is not enough: live and beta builds both report their version tag as the branch.

# steam's name for the branch in a game folder ('public' is live), or $null when steam has no record of it
function Get-SteamBranch([string]$GamePath) {
    # a copy fetched by sts2-dev-mcp/scripts/fetch-branch.ps1 carries its own record
    $record = Join-Path $GamePath 'branch.json'
    if (Test-Path $record) { return (Get-Content $record -Raw | ConvertFrom-Json).beta }
    $manifest = Join-Path (Split-Path (Split-Path $GamePath)) 'appmanifest_2868840.acf'
    if (-not (Test-Path $manifest)) { return $null }
    # MountedConfig is the branch on disk; UserConfig is the one steam will switch to
    $mounted = [regex]::Match((Get-Content $manifest -Raw), '"MountedConfig"\s*\{([^{}]*)\}')
    if (-not $mounted.Success) { return $null }
    $key = [regex]::Match($mounted.Groups[1].Value, '"BetaKey"\s+"([^"]+)"')
    if ($key.Success) { return $key.Groups[1].Value }
    return 'public'
}

# folder and tag prefix in the decompiled repo: 'main' for live, the sanitized branch name for anything else
function Get-ReferenceBranch([string]$GamePath, $Info) {
    $branch = Get-SteamBranch $GamePath
    if (-not $branch) { $branch = if ($Info.branch -and $Info.branch -ne $Info.version) { $Info.branch } else { 'public' } }
    if ($branch -eq 'public') { return 'main' }
    return ($branch -replace '[^A-Za-z0-9_.-]', '_')
}
