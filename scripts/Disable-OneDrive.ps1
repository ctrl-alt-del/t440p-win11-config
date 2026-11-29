#Requires -Version 5.1
<#
.SYNOPSIS
Stops OneDrive and prevents it from starting or syncing again.

.DESCRIPTION
Stops the OneDrive processes, removes the per-user startup entry, clears the taskbar
startup approval flag, hides the OneDrive node in Explorer, and (when elevated) sets the
OneDrive file-sync policy. The local OneDrive folder is not touched and no files are
deleted.

The change is reversible: remove the registry values listed in docs/windows-tuning.md,
then start OneDrive again from the Start menu.

.PARAMETER Uninstall
Also run OneDriveSetup.exe /uninstall. This removes the OneDrive client, not the local
files. Use only when you are sure the sync client is not needed.

.EXAMPLE
.\scripts\Disable-OneDrive.ps1 -WhatIf

.EXAMPLE
.\scripts\Disable-OneDrive.ps1
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

Write-Section 'OneDrive'
Write-Info "Mode:       $(if ($WhatIfPreference) { 'preview (-WhatIf)' } else { 'apply' })"

$processNames = @('OneDrive', 'OneDriveStandaloneUpdater', 'OneDriveWidgetHost', 'FileCoAuth')
foreach ($name in $processNames) {
    $processes = @(Get-Process -Name $name -ErrorAction SilentlyContinue)
    foreach ($process in $processes) {
        if ($PSCmdlet.ShouldProcess("$name (PID $($process.Id))", 'Stop process')) {
            try {
                Stop-Process -Id $process.Id -Force -ErrorAction Stop
                Write-Ok "Stopped $name (PID $($process.Id))"
            } catch {
                Write-Warn "Could not stop $name (PID $($process.Id)): $($_.Exception.Message)"
            }
        }
    }
}

$runKeys = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
)
foreach ($key in $runKeys) {
    if (-not (Test-Path -LiteralPath $key)) {
        continue
    }
    $value = (Get-ItemProperty -LiteralPath $key -Name 'OneDrive' -ErrorAction SilentlyContinue).OneDrive
    if ($null -ne $value) {
        if ($PSCmdlet.ShouldProcess("$key\OneDrive", 'Remove startup entry')) {
            Remove-ItemProperty -LiteralPath $key -Name 'OneDrive' -Force
            Write-Ok "Removed startup entry from $key"
        }
    }
}

$approvedKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'
if (Test-Path -LiteralPath $approvedKey) {
    $approved = (Get-ItemProperty -LiteralPath $approvedKey -Name 'OneDrive' -ErrorAction SilentlyContinue).OneDrive
    if ($null -ne $approved) {
        if ($PSCmdlet.ShouldProcess("$approvedKey\OneDrive", 'Clear startup approval')) {
            Remove-ItemProperty -LiteralPath $approvedKey -Name 'OneDrive' -Force
            Write-Ok 'Cleared the StartupApproved entry'
        }
    }
}

if (Test-Admin) {
    $policyKey = 'HKLM:\Software\Policies\Microsoft\Windows\OneDrive'
    if ($PSCmdlet.ShouldProcess($policyKey, 'Set OneDrive file-sync policies')) {
        if (-not (Test-Path -LiteralPath $policyKey)) {
            New-Item -Path $policyKey -Force | Out-Null
        }
        New-ItemProperty -LiteralPath $policyKey -Name 'DisableFileSyncNGSC' -Value 1 -PropertyType DWord -Force | Out-Null
        New-ItemProperty -LiteralPath $policyKey -Name 'DisableFileSync' -Value 1 -PropertyType DWord -Force | Out-Null
        Write-Ok 'Set DisableFileSyncNGSC=1 and DisableFileSync=1'
    }
} else {
    Write-Warn 'Not elevated: the machine-wide OneDrive policies were not set.'
}

# Hide the OneDrive node in Explorer's navigation pane.
$clsid = '{018D5C66-4533-4307-9B53-224DE2ED1FE6}'
$navKey = "HKCU:\Software\Classes\CLSID\$clsid"
if ($PSCmdlet.ShouldProcess($navKey, 'Hide OneDrive from Explorer')) {
    if (-not (Test-Path -LiteralPath $navKey)) {
        New-Item -Path $navKey -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $navKey -Name 'System.IsPinnedToNameSpaceTree' -Value 0 -PropertyType DWord -Force | Out-Null
    Write-Ok 'Hid OneDrive from the Explorer navigation pane'
}

if ($Uninstall) {
    $setup = Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive\OneDriveSetup.exe'
    if (-not (Test-Path -LiteralPath $setup)) {
        $setup = Join-Path $env:SystemRoot 'System32\OneDriveSetup.exe'
    }
    if (Test-Path -LiteralPath $setup) {
        if ($PSCmdlet.ShouldProcess($setup, 'Uninstall OneDrive')) {
            $process = Start-Process -FilePath $setup -ArgumentList '/uninstall' -Wait -PassThru
            if ($process.ExitCode -eq 0) {
                Write-Ok 'OneDrive uninstalled'
            } else {
                Write-Warn "OneDrive uninstaller exited with $($process.ExitCode)"
            }
        }
    } else {
        Write-Warn 'OneDriveSetup.exe was not found; nothing to uninstall.'
    }
}

if ($WhatIfPreference) {
    Write-Info 'Preview only. Re-run without -WhatIf to stop and disable OneDrive.'
} else {
    Write-Ok 'OneDrive is stopped and will not start automatically.'
}
Write-Info 'Local files under the OneDrive folder were left untouched.'
