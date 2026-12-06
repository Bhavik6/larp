# Verifies that bin/launch.ps1 keeps explicit environment values instead of
# overwriting them with its defaults. Uses -DryRun; it never starts the game.
param(
    [string]$LauncherPath = (Join-Path $PSScriptRoot "..\..\..\Larp\bin\launch.ps1")
)

$ErrorActionPreference = "Stop"

if (!(Test-Path $LauncherPath)) {
    throw "Launcher not found: $LauncherPath (pass -LauncherPath)"
}
$LauncherPath = (Resolve-Path $LauncherPath).Path

$names = @(
    "LARP_FRAME_RATE",
    "LARP_KEEP_DRAWN_PIPELINES",
    "LARP_SUBRENDER_WORKERS",
    "LARP_OPT_VIEW_MIRROR",
    "LARP_OPT_COPY_BATCH",
    "LARP_OPT_RELEASE_HELD",
    "LARP_OPT_LIST_REUSE"
)

function Invoke-LauncherDryRun {
    param([hashtable]$Values)

    $saved = @{}
    foreach ($name in $names) {
        $saved[$name] = [Environment]::GetEnvironmentVariable($name, "Process")
        [Environment]::SetEnvironmentVariable($name, $null, "Process")
    }
    foreach ($name in $Values.Keys) {
        [Environment]::SetEnvironmentVariable($name, $Values[$name], "Process")
    }

    try {
        $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass `
            -File $LauncherPath -DryRun -Console series-x 2>&1
        $exit = $LASTEXITCODE
    }
    finally {
        foreach ($name in $names) {
            [Environment]::SetEnvironmentVariable($name, $saved[$name], "Process")
        }
    }

    if ($exit -ne 0) {
        throw "launch.ps1 -DryRun exited $exit`n$($output | Out-String)"
    }

    $effective = @{}
    foreach ($line in $output) {
        if ("$line" -match '^EFFECTIVE ([^=]+)=(.*)$') {
            $effective[$matches[1]] = $matches[2]
        }
    }
    return $effective
}

function Assert-Effective {
    param([hashtable]$Actual, [hashtable]$Expected)
    $failed = @()
    foreach ($name in $Expected.Keys) {
        if (!$Actual.ContainsKey($name)) {
            $failed += "$name missing from dry-run output"
        }
        elseif ($Actual[$name] -ne $Expected[$name]) {
            $failed += "$name expected '$($Expected[$name])' but got '$($Actual[$name])'"
        }
    }
    if ($failed.Count -gt 0) {
        throw ($failed -join "; ")
    }
}

$defaults = Invoke-LauncherDryRun @{}
Assert-Effective $defaults @{
    LARP_FRAME_RATE = "30"
    LARP_KEEP_DRAWN_PIPELINES = "1"
    LARP_SUBRENDER_WORKERS = "6"
    LARP_OPT_VIEW_MIRROR = "unset (default on)"
    LARP_OPT_COPY_BATCH = "unset (default on)"
    LARP_OPT_RELEASE_HELD = "unset (default on)"
    LARP_OPT_LIST_REUSE = "unset (default on)"
}
Write-Host "PASS defaults"

$overrides = Invoke-LauncherDryRun @{
    LARP_FRAME_RATE = "45"
    LARP_KEEP_DRAWN_PIPELINES = "0"
    LARP_SUBRENDER_WORKERS = "8"
    LARP_OPT_VIEW_MIRROR = "0"
    LARP_OPT_COPY_BATCH = "0"
    LARP_OPT_RELEASE_HELD = "0"
    LARP_OPT_LIST_REUSE = "0"
}
Assert-Effective $overrides @{
    LARP_FRAME_RATE = "45"
    LARP_KEEP_DRAWN_PIPELINES = "0"
    LARP_SUBRENDER_WORKERS = "8"
    LARP_OPT_VIEW_MIRROR = "0"
    LARP_OPT_COPY_BATCH = "0"
    LARP_OPT_RELEASE_HELD = "0"
    LARP_OPT_LIST_REUSE = "0"
}
Write-Host "PASS overrides"
Write-Host "PASS launcher precedence"
