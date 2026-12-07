# Links the addon folder into the game with a directory junction, so edits are live after /reload.
# No admin rights or Developer Mode needed. Safe to re-run.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/link.ps1 [-AddOnsPath <path>] [-Remove]

param(
    [string]$AddOnsPath = 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns',
    [switch]$Remove
)

. "$PSScriptRoot\common.ps1"

$source = Join-Path $RepoRoot 'JustBetterCharacterPane'
$link = Join-Path $AddOnsPath 'JustBetterCharacterPane'

if (-not (Test-Path $AddOnsPath)) { throw "AddOns folder not found: $AddOnsPath" }

$existing = Get-Item $link -ErrorAction SilentlyContinue
if ($existing) {
    if ($existing.LinkType -ne 'Junction') {
        throw "$link exists and is not a junction. Move it away first; this script will not delete it."
    }
    if ($Remove) {
        # Removes the junction only, never the files it points to.
        $existing.Delete()
        Write-Host "removed  $link"
        exit 0
    }
    if ($existing.Target -contains $source) {
        Write-Host "ok       $link -> $source"
        exit 0
    }
    throw "$link already points to $($existing.Target). Run with -Remove first."
}
if ($Remove) {
    Write-Host 'nothing to remove'
    exit 0
}

New-Item -ItemType Junction -Path $link -Target $source | Out-Null
Write-Host "linked   $link -> $source"
