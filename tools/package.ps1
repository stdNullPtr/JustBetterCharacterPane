# Builds the release zip in dist/: the addon folder alone, which is what CurseForge and players
# unpack into Interface\AddOns. The version comes from the TOC.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/package.ps1 [-AllowDev]

param(
    # Package a development version too (to hand someone a test build).
    [switch]$AllowDev
)

. "$PSScriptRoot\common.ps1"

$addon = 'JustBetterCharacterPane'
$source = Join-Path $RepoRoot $addon
$versionLine = Get-Content (Join-Path $source "$addon.toc") | Where-Object { $_ -match '^## Version:\s*\S' } |
    Select-Object -First 1
if (-not $versionLine) { throw 'The TOC has no "## Version" line.' }
$version = ($versionLine -replace '^## Version:\s*', '').Trim()
if ($version -match 'dev' -and -not $AllowDev) {
    throw "Version $version is a development version. Set the release version in the TOC first, or pass -AllowDev."
}

$dist = Join-Path $RepoRoot 'dist'
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$zip = Join-Path $dist "$addon-$version.zip"
if (Test-Path $zip) { Remove-Item $zip }

# Written entry by entry instead of with Compress-Archive: Windows PowerShell 5.1 stores paths
# with backslashes, which other systems unpack as file names instead of folders.
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stream = [System.IO.File]::Open($zip, [System.IO.FileMode]::Create)
$archive = New-Object System.IO.Compression.ZipArchive($stream, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in Get-ChildItem -Path $source -Recurse -File | Sort-Object FullName) {
        $name = $file.FullName.Substring($RepoRoot.Length + 1).Replace('\', '/')
        $entry = $archive.CreateEntry($name, [System.IO.Compression.CompressionLevel]::Optimal)
        $target = $entry.Open()
        $content = [System.IO.File]::OpenRead($file.FullName)
        try { $content.CopyTo($target) } finally { $content.Dispose(); $target.Dispose() }
        Write-Host "  $name"
    }
} finally {
    $archive.Dispose()
    $stream.Dispose()
}

$hash = (Get-FileHash -Algorithm SHA256 -Path $zip).Hash.ToLowerInvariant()
Write-Host "wrote    $zip"
Write-Host "sha256   $hash"
