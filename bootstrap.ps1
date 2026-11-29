#Requires -Version 5.1
<#
.SYNOPSIS
Applies the ThinkPad T440p configuration in a fixed, idempotent order.

.DESCRIPTION
Runs the individual scripts in scripts/ and keeps going if one step fails, so a missing
prerequisite does not block the remaining work. Every step supports -WhatIf, writes a
backup before replacing a file, and logs to logs/ when not previewing.

.PARAMETER SkipPath
Skip the user PATH update.

.PARAMETER SkipPackages
Skip the winget import.

.PARAMETER SkipProfile
Skip the PowerShell profile installation.

.PARAMETER SkipShell
Skip the Git Bash startup files and Clink tuning.

.PARAMETER SkipDebloat
Skip the removal of preinstalled consumer apps.

.PARAMETER SkipDriverPolicy
Skip the Windows Update driver-install block.

.PARAMETER SkipLogiLdaStartup
Skip the stale LogiLDA startup cleanup.

.PARAMETER SkipOneDrive
Skip stopping and disabling OneDrive.

.PARAMETER SkipTouchpad
Skip the Synaptics touchpad tuning.

.PARAMETER SkipGitConfig
Skip the ~/.gitconfig installation.

.PARAMETER SkipTerminal
Skip the Windows Terminal settings.

.PARAMETER SkipPower
Skip the power timeout changes.

.PARAMETER SkipReport
Skip the final machine report.

.EXAMPLE
.\bootstrap.ps1 -WhatIf

.EXAMPLE
.\bootstrap.ps1
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$SkipPath,
    [switch]$SkipPackages,
    [switch]$SkipProfile,
    [switch]$SkipShell,
    [switch]$SkipDebloat,
    [switch]$SkipDriverPolicy,
    [switch]$SkipLogiLdaStartup,
    [switch]$SkipOneDrive,
    [switch]$SkipTouchpad,
    [switch]$SkipGitConfig,
    [switch]$SkipTerminal,
    [switch]$SkipPower,
    [switch]$SkipReport
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\scripts\lib\Common.ps1"

$repoRoot = Get-RepoRoot
$logStarted = $false
$logPath = $null
$failures = New-Object System.Collections.Generic.List[string]

Write-Section 't440p-win11-config bootstrap'
Write-Info "Repository: $repoRoot"
Write-Info ("Mode:       {0}" -f $(if ($WhatIfPreference) { 'preview (-WhatIf)' } else { 'apply' }))
if (-not (Test-Admin)) {
    Write-Warn 'Not elevated: power settings and machine-wide installers may fail.'
}

if (-not $WhatIfPreference) {
    $logDir = Join-Path $repoRoot 'logs'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $logPath = Join-Path $logDir ("bootstrap-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    try {
        Start-Transcript -Path $logPath -Force | Out-Null
        $logStarted = $true
        Write-Info "Log:        $logPath"
    } catch {
        Write-Warn "Could not start the transcript: $($_.Exception.Message)"
    }
}

function Invoke-BootstrapStep {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Script,
        [hashtable]$Parameters = @{},
        [switch]$NoWhatIf
    )

    if ($NoWhatIf) {
        $Parameters['WhatIf'] = $false
    } elseif ($WhatIfPreference) {
        $Parameters['WhatIf'] = $true
    }

    try {
        & (Join-Path $repoRoot $Script) @Parameters
    } catch {
        Write-Fail "$Name failed: $($_.Exception.Message)"
        $failures.Add($Name)
    }
}

try {
    if (-not $SkipPath) {
        Invoke-BootstrapStep -Name 'Developer PATH' -Script 'scripts\Register-DeveloperPath.ps1'
    }
    if (-not $SkipPackages) {
        Invoke-BootstrapStep -Name 'Packages' -Script 'scripts\Install-Packages.ps1' -Parameters @{ Set = 'Core' }
    }
    if (-not $SkipProfile) {
        Invoke-BootstrapStep -Name 'PowerShell profile' -Script 'scripts\Install-PowerShellProfile.ps1'
    }
    if (-not $SkipShell) {
        Invoke-BootstrapStep -Name 'Shell configuration' -Script 'scripts\Install-ShellConfig.ps1'
    }
    if (-not $SkipDebloat) {
        Invoke-BootstrapStep -Name 'Bloatware removal' -Script 'scripts\Remove-Bloatware.ps1'
    }
    if (-not $SkipDriverPolicy) {
        Invoke-BootstrapStep -Name 'Windows Update driver policy' -Script 'scripts\Set-DriverUpdatePolicy.ps1'
    }
    if (-not $SkipLogiLdaStartup) {
        Invoke-BootstrapStep -Name 'LogiLDA startup cleanup' -Script 'scripts\Remove-LogiLDAStartup.ps1'
    }
    if (-not $SkipOneDrive) {
        Invoke-BootstrapStep -Name 'OneDrive' -Script 'scripts\Disable-OneDrive.ps1'
    }
    if (-not $SkipTouchpad) {
        Invoke-BootstrapStep -Name 'Touchpad' -Script 'scripts\Set-Touchpad.ps1'
    }
    if (-not $SkipGitConfig) {
        Invoke-BootstrapStep -Name 'Git configuration' -Script 'scripts\Install-GitConfig.ps1'
    }
    if (-not $SkipTerminal) {
        Invoke-BootstrapStep -Name 'Windows Terminal' -Script 'scripts\Install-TerminalSettings.ps1'
    }
    if (-not $SkipPower) {
        Invoke-BootstrapStep -Name 'Power settings' -Script 'scripts\Set-PowerSettings.ps1'
    }
    if (-not $SkipReport) {
        Invoke-BootstrapStep -Name 'Machine report' -Script 'scripts\Get-MachineReport.ps1' -NoWhatIf
    }
} finally {
    Write-Section 'Summary'
    if ($failures.Count -gt 0) {
        Write-Fail ("{0} step(s) failed: {1}" -f $failures.Count, ($failures -join ', '))
        Write-Info 'Fix the errors above and re-run; completed steps are idempotent.'
    } else {
        Write-Ok 'All selected steps completed.'
        Write-Info 'Next: reboot, then confirm the display state and tune the touchpad.'
        Write-Info 'Post-incident checklist: docs/incidents/2026-11-29-nvidia-boot-loop.md.'
    }

    if ($logStarted) {
        Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
    }
}

if ($failures.Count -gt 0) {
    exit 1
}
exit 0
