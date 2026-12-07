# Shared helpers for the tool scripts. Dot-source it: . "$PSScriptRoot\common.ps1"

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$BinDir = Join-Path $PSScriptRoot 'bin'
$VendorDir = Join-Path $PSScriptRoot 'vendor'

function Find-LuaJIT {
    $onPath = Get-Command luajit -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\LuaJIT\bin\luajit.exe'),
        (Join-Path $env:ProgramFiles 'LuaJIT\bin\luajit.exe')
    )
    foreach ($candidate in $candidates) {
        if (Test-Path $candidate) { return $candidate }
    }
    return $null
}
