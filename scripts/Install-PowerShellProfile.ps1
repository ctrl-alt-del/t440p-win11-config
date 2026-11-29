#Requires -Version 5.1
<#
.SYNOPSIS
Installs the repository's PowerShell profile for Windows PowerShell 5.1 and, when
present, PowerShell 7.

.DESCRIPTION
The first version of any existing profile is copied to backups/<timestamp>/ before it is
replaced. Re-running with an unchanged source is a no-op.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

$source = Join-Path (Get-RepoRoot) 'config\powershell\Microsoft.PowerShell_profile.ps1'
$documents = [Environment]::GetFolderPath('MyDocuments')

$targets = New-Object System.Collections.Generic.List[string]
$targets.Add((Join-Path $documents 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'))

if (Test-CommandExists -Name 'pwsh') {
    $targets.Add((Join-Path $documents 'PowerShell\Microsoft.PowerShell_profile.ps1'))
} else {
    Write-Info 'PowerShell 7 is not installed; skipping its profile path.'
}

Write-Section 'PowerShell profile'
foreach ($target in $targets) {
    Install-RepoFile -Source $source -Destination $target
}

Write-Info "Edit $source and re-run this script (or 'reload') to apply changes."
