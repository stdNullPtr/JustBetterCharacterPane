# Installs the pinned development tools into tools/bin and tools/vendor (both git-ignored).
# Safe to re-run. Every download is checked against the SHA-256 recorded here; a mismatch stops
# the script. To upgrade a tool: change its version, URL and hash in this file, in one commit.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/setup.ps1 [-InstallLuaJIT]

param(
    # Install LuaJIT with winget when it is missing (used by CI).
    [switch]$InstallLuaJIT
)

. "$PSScriptRoot\common.ps1"
$ProgressPreference = 'SilentlyContinue'

$Downloads = @(
    @{
        Name   = 'luacheck 1.2.0'
        Url    = 'https://github.com/lunarmodules/luacheck/releases/download/v1.2.0/luacheck.exe'
        Sha256 = '0f1c69c4d09f1ebb4d8df14c215e4553e2e639bd4cb7bf3c639b0daa6198317b'
        File   = 'luacheck.exe'
        Marker = 'luacheck.exe'
    },
    @{
        Name      = 'StyLua 2.6.0'
        Url       = 'https://github.com/JohnnyMorganz/StyLua/releases/download/v2.6.0/stylua-windows-x86_64.zip'
        Sha256    = 'fd13b4014e3b779c244bbc03f2c282e357f15bc526de6a6fa5ecbc447538313c'
        File      = 'stylua-2.6.0.zip'
        ExtractTo = '.'
        Marker    = 'stylua.exe'
    },
    @{
        Name      = 'lua-language-server 3.19.2'
        Url       = 'https://github.com/LuaLS/lua-language-server/releases/download/3.19.2/lua-language-server-3.19.2-win32-x64.zip'
        Sha256    = '4a3dc851b3b31e7b75a23f645d1ba4a2137579a55f5fa4edbb17a3e2a6254044'
        File      = 'luals-3.19.2.zip'
        ExtractTo = 'luals-3.19.2'
        Marker    = 'luals-3.19.2\bin\lua-language-server.exe'
    }
)

# Git sources, pinned to a commit. Git verifies the content against the commit hash.
$WowApiRepo = 'https://github.com/Ketho/vscode-wow-api.git'
$WowApiCommit = 'd0b5b51fac4c52c493371b9b18e66ce604ea4326'
$ResourcesRaw = 'https://raw.githubusercontent.com/Ketho/BlizzardInterfaceResources'
$ResourcesCommit = 'e230342a476eb4ef484ba7b34adc0da6ecc6acc1' # branch "forever"
$ResourceFiles = @('GlobalAPI.lua', 'FrameXML.lua', 'Frames.lua', 'Mixins.lua', 'Events.lua')

New-Item -ItemType Directory -Force -Path $BinDir, $VendorDir | Out-Null

foreach ($item in $Downloads) {
    $marker = Join-Path $BinDir $item.Marker
    if (Test-Path $marker) {
        Write-Host "ok       $($item.Name)"
        continue
    }
    $target = Join-Path $BinDir $item.File
    Write-Host "download $($item.Name)"
    Invoke-WebRequest -Uri $item.Url -OutFile $target -UseBasicParsing
    $actual = (Get-FileHash -Algorithm SHA256 -Path $target).Hash.ToLowerInvariant()
    if ($actual -ne $item.Sha256) {
        Remove-Item $target
        throw "SHA-256 mismatch for $($item.Name): expected $($item.Sha256), got $actual"
    }
    if ($item.ExtractTo) {
        Expand-Archive -Path $target -DestinationPath (Join-Path $BinDir $item.ExtractTo) -Force
        Remove-Item $target
    }
}

$wowApiDir = Join-Path $VendorDir 'vscode-wow-api'
$wowApiHead = if (Test-Path $wowApiDir) { git -C $wowApiDir rev-parse HEAD } else { '' }
if ($wowApiHead -eq $WowApiCommit) {
    Write-Host 'ok       WoW API annotations'
} else {
    Write-Host 'fetch    WoW API annotations'
    if (-not (Test-Path $wowApiDir)) {
        git init --quiet $wowApiDir
        git -C $wowApiDir remote add origin $WowApiRepo
    }
    git -C $wowApiDir fetch --quiet --depth 1 origin $WowApiCommit
    git -C $wowApiDir -c advice.detachedHead=false checkout --quiet FETCH_HEAD
}

$resourcesDir = Join-Path $VendorDir "resources-$ResourcesCommit"
if (Test-Path $resourcesDir) {
    Write-Host 'ok       Forever API lists'
} else {
    Write-Host 'download Forever API lists'
    $partial = "$resourcesDir.partial"
    New-Item -ItemType Directory -Force -Path $partial | Out-Null
    foreach ($file in $ResourceFiles) {
        $url = "$ResourcesRaw/$ResourcesCommit/Resources/$file"
        Invoke-WebRequest -Uri $url -OutFile (Join-Path $partial $file) -UseBasicParsing
    }
    Rename-Item $partial $resourcesDir
}
Set-Content -Path (Join-Path $VendorDir 'resources-path.txt') -Value $resourcesDir -NoNewline

$luajit = Find-LuaJIT
if (-not $luajit -and $InstallLuaJIT) {
    Write-Host 'install  LuaJIT (winget)'
    winget install --id DEVCOM.LuaJIT -e --accept-source-agreements --accept-package-agreements
    $luajit = Find-LuaJIT
}
if ($luajit) {
    Write-Host "ok       LuaJIT ($luajit)"
} else {
    Write-Warning 'LuaJIT not found. Install it: winget install --id DEVCOM.LuaJIT -e'
}

git -C $RepoRoot config core.hooksPath .githooks
Write-Host 'ok       git hooks (.githooks)'
