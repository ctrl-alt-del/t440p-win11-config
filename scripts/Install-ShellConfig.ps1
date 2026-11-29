#Requires -Version 5.1
<#
.SYNOPSIS
Installs the Git Bash startup files and tunes Clink for cmd.exe.

.DESCRIPTION
PowerShell gets its fuzzy history from config/powershell and the PSFzf module.
This script covers the other two shells:
  * ~/.bashrc and ~/.bash_profile for Git Bash (history, fzf, zoxide, aliases).
  * Clink history size and sharing for cmd.exe.

PSFzf is an optional module because it needs PowerShell Gallery access. Install it once:
  Install-Module PSFzf -Scope CurrentUser -Force
The profile falls back to PSReadLine's built-in reverse search when it is absent.

.EXAMPLE
.\scripts\Install-ShellConfig.ps1 -WhatIf

.EXAMPLE
.\scripts\Install-ShellConfig.ps1
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

Write-Section 'Shell configuration'

$files = @(
    @{ Source = (Join-Path $RepoRoot 'config\git-bash\bashrc'); Destination = (Join-Path $env:USERPROFILE '.bashrc') },
    @{ Source = (Join-Path $RepoRoot 'config\git-bash\bash_profile'); Destination = (Join-Path $env:USERPROFILE '.bash_profile') }
)
foreach ($file in $files) {
    Install-RepoFile -Source $file.Source -Destination $file.Destination
}

$clink = Join-Path ${env:ProgramFiles(x86)} 'clink\clink.bat'
if (Test-Path -LiteralPath $clink) {
    $settings = @(
        @{ Name = 'history.max_lines'; Value = '32768' },
        @{ Name = 'history.shared'; Value = 'True' }
    )
    foreach ($setting in $settings) {
        if ($PSCmdlet.ShouldProcess("Clink $($setting.Name)", "Set to $($setting.Value)")) {
            & $clink set $setting.Name $setting.Value | Out-Null
            if ($LASTEXITCODE -ne 0) {
                Write-Warn "Clink rejected $($setting.Name)"
            } else {
                Write-Ok "Clink: $($setting.Name) = $($setting.Value)"
            }
        }
    }
} else {
    Write-Info "Clink not installed; cmd.exe keeps its default history. Install with: winget install chrisant996.Clink"
}

$psfzf = @(Get-Module -ListAvailable -Name PSFzf -ErrorAction SilentlyContinue)
if ($psfzf.Count -gt 0) {
    Write-Ok "PSFzf available: $($psfzf[0].Version)"
} else {
    Write-Warn 'PSFzf is not installed; PowerShell falls back to built-in history search.'
    Write-Info 'Install it with: Install-Module PSFzf -Scope CurrentUser -Force'
}

Write-Info 'Open a new Git Bash / cmd / PowerShell window to pick up the changes.'
