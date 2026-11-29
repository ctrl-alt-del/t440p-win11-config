#Requires -Version 5.1
<#
.SYNOPSIS
Blocks Windows Update from installing or replacing device drivers.

.DESCRIPTION
Sets the two Windows opt-outs that keep drivers out of Windows Update while leaving
quality and security updates enabled:

  HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching
      SearchOrderConfig = 0
  HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate
      ExcludeWUDriversInQualityUpdate = 1

The machine needs this because Windows Update reinstalled NVIDIA 398.36 after it had
been removed, which restored the 2026-11-29 0x1E boot loop. See
docs/incidents/2026-11-29-nvidia-boot-loop.md.

Quality, security, and .NET updates still install normally. Drivers then have to be
installed deliberately: Lenovo System Update, a manual package, or a Windows Update
offer you accept after lifting the block. The change is checkpoint-simple to undo with
-Revert, which removes both values and restores the Windows defaults.

.PARAMETER Revert
Remove both opt-outs instead of setting them. Windows Update will offer drivers again.

.EXAMPLE
.\scripts\Set-DriverUpdatePolicy.ps1 -WhatIf

.EXAMPLE
.\scripts\Set-DriverUpdatePolicy.ps1

.EXAMPLE
.\scripts\Set-DriverUpdatePolicy.ps1 -Revert -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Revert
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

Write-Section 'Windows Update driver policy'
Write-Info "Mode:       $(if ($WhatIfPreference) { 'preview (-WhatIf)' } else { 'apply' })"

if (-not $WhatIfPreference -and -not (Test-Admin)) {
    throw 'This script writes machine-wide registry values and needs an elevated shell.'
}
if ($WhatIfPreference -and -not (Test-Admin)) {
    Write-Warn 'Not elevated: this preview can read the current values but cannot apply them.'
}

$targets = @(
    [pscustomobject]@{
        Path  = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching'
        Name  = 'SearchOrderConfig'
        Value = 0
        Label = 'Windows Update driver search'
    },
    [pscustomobject]@{
        Path  = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
        Name  = 'ExcludeWUDriversInQualityUpdate'
        Value = 1
        Label = 'driver exclusion in quality updates'
    }
)

$failures = New-Object System.Collections.Generic.List[string]

function Get-PolicyValue {
    param([string]$Path, [string]$Name)
    $item = Get-ItemProperty -LiteralPath $Path -ErrorAction SilentlyContinue
    if ($null -eq $item) {
        return $null
    }
    $property = $item.PSObject.Properties[$Name]
    if ($null -eq $property) {
        return $null
    }
    return $property.Value
}

foreach ($target in $targets) {
    $current = Get-PolicyValue -Path $target.Path -Name $target.Name

    if ($Revert) {
        if ($null -eq $current) {
            Write-Ok "$($target.Label) is already at the Windows default (value absent)."
            continue
        }
        if ($PSCmdlet.ShouldProcess("$($target.Path)\$($target.Name)", 'Remove driver opt-out')) {
            Remove-ItemProperty -LiteralPath $target.Path -Name $target.Name -Force
            if ($null -eq (Get-PolicyValue -Path $target.Path -Name $target.Name)) {
                Write-Ok "Removed $($target.Name): Windows Update may offer drivers again."
            } else {
                Write-Fail "Could not remove $($target.Name)."
                $failures.Add($target.Name)
            }
        }
        continue
    }

    if ($null -ne $current -and [int]$current -eq $target.Value) {
        Write-Ok "$($target.Name) = $($target.Value) is already set."
        continue
    }

    if ($PSCmdlet.ShouldProcess("$($target.Path)\$($target.Name)", "Set to $($target.Value)")) {
        if (-not (Test-Path -LiteralPath $target.Path)) {
            New-Item -Path $target.Path -Force | Out-Null
        }
        New-ItemProperty -LiteralPath $target.Path -Name $target.Name -Value $target.Value `
            -PropertyType DWord -Force | Out-Null
        $after = Get-PolicyValue -Path $target.Path -Name $target.Name
        if ($null -ne $after -and [int]$after -eq $target.Value) {
            Write-Ok "Set $($target.Name) = $($target.Value)."
        } else {
            Write-Fail "Verification failed for $($target.Name); found '$after'."
            $failures.Add($target.Name)
        }
    }
}

if ($failures.Count -gt 0) {
    throw ("Driver policy verification failed: {0}" -f ($failures -join ', '))
}

if ($Revert) {
    Write-Warn 'Windows Update can install and replace drivers again. Re-enable the NVIDIA device only with a replacement driver ready.'
} else {
    Write-Ok 'Windows Update will no longer install or replace device drivers.'
    Write-Info 'Security and quality updates still flow; install drivers deliberately (Lenovo System Update or a manual package).'
}
