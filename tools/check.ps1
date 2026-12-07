# Runs every mandatory check. The pre-commit hook and CI both call this script.
# Exit code 0 only when all checks pass.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/check.ps1 [-Fix]

param(
    # Reformat files with StyLua and regenerate the README's tables instead of only checking them.
    [switch]$Fix
)

. "$PSScriptRoot\common.ps1"
# Tool failures are reported by exit code, not by PowerShell errors.
$ErrorActionPreference = 'Continue'

$stylua = Join-Path $BinDir 'stylua.exe'
$luacheck = Join-Path $BinDir 'luacheck.exe'
$luals = Join-Path $BinDir 'luals-3.19.2\bin\lua-language-server.exe'
$luajit = Find-LuaJIT

foreach ($tool in @($stylua, $luacheck, $luals, $luajit)) {
    if (-not $tool -or -not (Test-Path $tool)) {
        Write-Host 'A tool is missing. Run tools/setup.ps1 first.' -ForegroundColor Red
        exit 2
    }
}

$LuaDirs = @('JustBetterCharacterPane', 'tests', 'tools')
$failed = @()

function Invoke-Step([string]$name, [scriptblock]$body) {
    Write-Host "== $name" -ForegroundColor Cyan
    & $body
    if ($LASTEXITCODE -ne 0) { $script:failed += $name }
}

Push-Location $RepoRoot
try {
    Invoke-Step 'globals (generated list is current)' {
        & $luajit tools/gen-globals.lua --check
    }
    Invoke-Step 'format (StyLua)' {
        if ($Fix) { & $stylua @LuaDirs } else { & $stylua --check @LuaDirs }
    }
    Invoke-Step 'lint (luacheck)' {
        & $luacheck @LuaDirs --quiet
    }
    Invoke-Step 'types (lua-language-server)' {
        $logDir = Join-Path $BinDir 'luals-log'
        $report = Join-Path $logDir 'check.json'
        if (Test-Path $report) { Remove-Item $report }
        & $luals --check=. --checklevel=Warning --configpath="$RepoRoot\.luarc.json" `
            --logpath=$logDir --check_format=json --check_out_path=$report | Out-Null
        $exit = $LASTEXITCODE
        $problems = 0
        if (Test-Path $report) {
            $json = ConvertFrom-Json (Get-Content $report -Raw)
            # With no problems the report is an empty JSON array, not an object.
            $files = if ($json -is [array] -or $null -eq $json) { @() } else { $json.PSObject.Properties }
            foreach ($file in $files) {
                $path = [uri]::UnescapeDataString($file.Name) -replace '^file:///', ''
                foreach ($problem in $file.Value) {
                    $problems++
                    $line = $problem.range.start.line + 1
                    Write-Host "    ${path}:${line}: $($problem.message) [$($problem.code)]"
                }
            }
        }
        Write-Host "    $problems problems"
        # Fail on a reported problem, and also when the tool itself failed without a report.
        $global:LASTEXITCODE = if ($problems -gt 0 -or $exit -ne 0) { 1 } else { 0 }
    }
    Invoke-Step 'tests (LuaJIT)' {
        & $luajit tests/run.lua
    }
    Invoke-Step 'docs (README matches the addon)' {
        if ($Fix) { & $luajit tools/readme.lua } else { & $luajit tools/readme.lua --check }
    }
} finally {
    Pop-Location
}

if ($failed.Count -gt 0) {
    Write-Host "FAILED: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
