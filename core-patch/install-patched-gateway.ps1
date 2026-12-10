<#
.SYNOPSIS
  Builds LocalExile's Gateway with the stash-limit hooks (stash-limit-hooks.patch) and installs it into a LocalExile
  release, or puts the original back.

.DESCRIPTION
  Reads the release's commit from release.json, checks that commit out of LocalExile's repository (or uses -Source),
  applies the patch, publishes the Gateway as build-release.ps1 does, and replaces app\GameServer.Gateway.dll and .pdb.
  The originals are kept in app-original-<version>\ the first time. Run it again after every LocalExile update: an
  update brings an unpatched Gateway, and the stashlimits mod then fails to compile until this script is run.
  Close LocalExile first. Needs git and the .NET 10 SDK.

.EXAMPLE
  .\install-patched-gateway.ps1 -LocalExile D:\Games\LocalExile\LocalExile
.EXAMPLE
  .\install-patched-gateway.ps1 -LocalExile D:\Games\LocalExile\LocalExile -Restore
#>
param(
    [Parameter(Mandatory)] [string]$LocalExile,
    # A LocalExile checkout at the release's commit, instead of cloning one (it is patched in place).
    [string]$Source,
    [switch]$Restore
)
$ErrorActionPreference = 'Stop'
function Check-Exit([string]$what) { if ($LASTEXITCODE -ne 0) { throw "$what failed (exit $LASTEXITCODE)." } }

$root = (Resolve-Path -LiteralPath $LocalExile).Path
$release = Get-Content -Raw (Join-Path $root 'release.json') | ConvertFrom-Json
$app = Join-Path $root 'app'
$backup = Join-Path $root "app-original-$($release.version)"
$files = 'GameServer.Gateway.dll', 'GameServer.Gateway.pdb'

if (Get-Process -Name 'GameServer.Gateway' -ErrorAction SilentlyContinue) { throw 'The Gateway is running: close LocalExile first.' }

if ($Restore) {
    foreach ($f in $files) {
        if (-not (Test-Path (Join-Path $backup $f))) { throw "No original $f in $backup." }
        Copy-Item -LiteralPath (Join-Path $backup $f) -Destination $app -Force
    }
    Write-Host "Restored the original Gateway of LocalExile $($release.version). The stashlimits mod will not compile with it: disable it in Waypoint."
    return
}

$patch = Join-Path $PSScriptRoot 'stash-limit-hooks.patch'
$work = Join-Path ([IO.Path]::GetTempPath()) "localexile-stashlimits-$($release.commit.Substring(0, 7))"
if (-not $Source) {
    $Source = Join-Path $work 'src'
    if (-not (Test-Path (Join-Path $Source '.git'))) {
        git clone --filter=blob:none --no-checkout https://github.com/LocalExile/LocalExile.git $Source; Check-Exit 'git clone'
    }
    git -C $Source fetch --filter=blob:none origin $release.commit; Check-Exit 'git fetch'
    git -C $Source checkout --force --detach $release.commit; Check-Exit 'git checkout'
    git -C $Source clean -fdq -- src tests
}
$head = (git -C $Source rev-parse HEAD).Trim()
if ($head -ne $release.commit) { throw "$Source is at $head; LocalExile $($release.version) is $($release.commit)." }

# Windows PowerShell turns a redirected native stderr line into an error: not a stop here.
$ErrorActionPreference = 'Continue'
git -C $Source apply --check --reverse $patch 2>$null
$applied = $LASTEXITCODE -eq 0
$ErrorActionPreference = 'Stop'
if ($applied) { Write-Host 'The patch is already applied.' }
else { git -C $Source apply $patch; Check-Exit 'git apply (the patch does not fit this LocalExile version)' }

$out = Join-Path $work 'publish'
dotnet publish (Join-Path $Source 'src\GameServer.Gateway') -c Release "-p:Version=$($release.version)" `
    "-p:InformationalVersion=$($release.version)+$($release.commit).stashlimits" -p:SatelliteResourceLanguages=en `
    -r $release.runtime --self-contained true -o $out -v q -nologo
Check-Exit 'dotnet publish'

if (-not (Test-Path $backup)) {
    New-Item -ItemType Directory -Path $backup | Out-Null
    foreach ($f in $files) { Copy-Item -LiteralPath (Join-Path $app $f) -Destination $backup }
    Write-Host "Kept the original Gateway in $backup."
}
foreach ($f in $files) { Copy-Item -LiteralPath (Join-Path $out $f) -Destination $app -Force }
Write-Host "Installed the patched Gateway into $app. Start LocalExile; the Gateway log should say 'loaded stashlimits'."
