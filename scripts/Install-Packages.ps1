#Requires -Version 5.1
<#
.SYNOPSIS
Installs the package manifests with winget import.

.PARAMETER Set
Core (default) installs 7-Zip, PowerShell 7, VS Code, Python 3.12, ripgrep, and
Everything. Optional adds PowerToys, Notepad++, and VLC.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet('Core', 'Optional')]
    [string]$Set = 'Core'
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

$manifestName = if ($Set -eq 'Core') { 'winget-core.json' } else { 'winget-optional.json' }
$manifest = Join-Path (Get-RepoRoot) (Join-Path 'packages' $manifestName)

Write-Section "Packages ($Set)"

if (-not (Test-Path -LiteralPath $manifest)) {
    throw "Manifest not found: $manifest"
}

$winget = Get-Command -Name 'winget' -ErrorAction SilentlyContinue
if (-not $winget) {
    Write-Warn 'winget is not available. Install App Installer from the Microsoft Store, then re-run.'
    return
}

$version = (& winget --version 2>&1 | Out-String).Trim()
if ($LASTEXITCODE -ne 0) {
    Write-Warn ("winget could not start (exit {0}): {1}" -f $LASTEXITCODE, $version)
    Write-Info 'Inside the DSH sandbox this is error 0x8A150001; run the script from an elevated shell.'
    return
}
Write-Info "Using winget $version"

if (-not $PSCmdlet.ShouldProcess($manifest, "winget import ($Set)")) {
    return
}

& winget import `
    --import-file $manifest `
    --accept-package-agreements `
    --accept-source-agreements `
    --ignore-unavailable `
    --disable-interactivity

if ($LASTEXITCODE -ne 0) {
    Write-Warn ("winget import exited with {0}. Review the output above." -f $LASTEXITCODE)
    throw "winget import failed with exit code $LASTEXITCODE"
}

Write-Ok 'Package import finished.'
