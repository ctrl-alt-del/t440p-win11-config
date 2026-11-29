#Requires -Version 5.1
<#
.SYNOPSIS
Applies MacBook-like Synaptics touchpad settings for the T440p.

.DESCRIPTION
Writes the per-user Synaptics values that the control panel stores after a manual
tune. The settings are intentionally conservative: tap-to-click, natural two-finger
scrolling with moderate momentum, a light activation threshold, strong palm check,
pinch zoom, and middle-click on three-finger tap/click. Four-finger actions stay on
Action Center.

The script is idempotent and supports -WhatIf. It only touches HKCU, so it does not
need elevation. If the Synaptics driver is not installed the script warns and returns.

.PARAMETER SkipBackup
Do not export the current HKCU\Software\Synaptics tree into backups/.

.EXAMPLE
.\scripts\Set-Touchpad.ps1 -WhatIf

.EXAMPLE
.\scripts\Set-Touchpad.ps1
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$SkipBackup
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

$deviceKeys = @(
    'HKCU:\Software\Synaptics\SynTP\TouchPadSMB2cTM2722',
    'HKCU:\Software\Synaptics\SynTP\TouchPadPS2TM2722'
)
$presentDeviceKeys = @($deviceKeys | Where-Object { Test-Path -LiteralPath $_ })

Write-Section 'Synaptics touchpad'

if ($presentDeviceKeys.Count -eq 0) {
    Write-Warn 'Synaptics touchpad settings not found; install the driver first. Skipping.'
    return
}

if (-not $SkipBackup -and -not $WhatIfPreference) {
    $backupDir = Join-Path (Get-RepoRoot) (Join-Path 'backups' (Get-Date -Format 'yyyyMMdd-HHmmss'))
    if (-not (Test-Path -LiteralPath $backupDir)) {
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    }
    $backupFile = Join-Path $backupDir 'synaptics-touchpad.reg'
    & reg.exe export 'HKCU\Software\Synaptics' $backupFile /y | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Info "Backup: $backupFile"
    } else {
        Write-Warn "Could not export the current Synaptics settings (reg.exe exit $LASTEXITCODE)."
    }
}

function Set-TouchpadDword {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][int]$Value
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return 0
    }

    $current = (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction SilentlyContinue).$Name
    if ($null -ne $current -and [int]$current -eq $Value) {
        return 0
    }

    if ($WhatIfPreference) {
        Write-Info ("Would set {0} = {1} at {2}" -f $Name, $Value, $Path)
    } else {
        New-ItemProperty -LiteralPath $Path -Name $Name -PropertyType DWord -Value $Value -Force | Out-Null
        Write-Info ("Set {0} = {1}" -f $Name, $Value)
    }
    return 1
}

function Set-TouchpadZone {
    param(
        [Parameter(Mandatory = $true)][string]$ZoneRoot,
        [Parameter(Mandatory = $true)][string]$ZoneName
    )

    $zonePath = Join-Path $ZoneRoot $ZoneName
    if (-not (Test-Path -LiteralPath $zonePath)) {
        return 0
    }

    $changes = 0
    $changes += Set-TouchpadDword -Path $zonePath -Name 'SliderScale' -Value 144
    $changes += Set-TouchpadDword -Path $zonePath -Name 'SliderFriction' -Value 12
    return $changes
}

$changed = 0

# Tap, palm, and gesture behaviour. These match the values the 19.0.17.115 control
# panel writes after the manual tune.
$commonValues = [ordered]@{
    'TouchThreshold'           = 28
    'MomentumMotion'           = 1
    'MomentumMotionFriction'   = 100
    'PalmRT'                   = 6
    'TappingSpeed'             = 250
    '3FingerTapAction'         = 4
    '3FingerPressButtonAction' = 4
    '2FingerTapAction'         = 2
    '4FingerTapAction'         = 0
    'EnableClickingMask'       = 1023
}

foreach ($deviceKey in $presentDeviceKeys) {
    foreach ($name in $commonValues.Keys) {
        $changed += Set-TouchpadDword -Path $deviceKey -Name $name -Value $commonValues[$name]
    }

    $leaf = Split-Path -Leaf $deviceKey
    $zoneRoot = "HKCU:\Software\Synaptics\SynTPEnh\ZoneConfig\$leaf"
    foreach ($zone in @('2FVertical Scrolling', '2FHorizontal Scrolling', 'Vertical Scrolling', 'Horizontal Scrolling')) {
        $changed += Set-TouchpadZone -ZoneRoot $zoneRoot -ZoneName $zone
    }
}

if ($changed -eq 0) {
    Write-Ok 'Touchpad settings are already current.'
} elseif ($WhatIfPreference) {
    Write-Ok ("Would apply {0} touchpad value(s)." -f $changed)
} else {
    Write-Ok ("Applied {0} touchpad value(s)." -f $changed)
    Write-Info 'Sign out and back in (or restart the Synaptics service) so the driver reloads them.'
}
