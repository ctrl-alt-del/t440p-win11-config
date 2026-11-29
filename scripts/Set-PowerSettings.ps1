#Requires -Version 5.1
<#
.SYNOPSIS
Sets sensible AC/DC power timeouts for a laptop.

.DESCRIPTION
Display, sleep, hibernate, and disk timeouts are applied to the active power scheme.
powercfg accepts one setting per invocation, so AC and DC are applied separately.
Requires an elevated shell. The values are deliberately conservative for a 16 GB
ThinkPad that is usually plugged in at a desk.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

Write-Section 'Power settings'

if (-not (Test-Admin)) {
    Write-Warn 'Power settings need an elevated shell; skipping.'
    return
}

$changes = @(
    @{ Setting = 'monitor-timeout'; Ac = 15; Dc = 5; Label = 'Display off' },
    @{ Setting = 'standby-timeout'; Ac = 30; Dc = 15; Label = 'Sleep' },
    @{ Setting = 'hibernate-timeout'; Ac = 120; Dc = 60; Label = 'Hibernate' },
    @{ Setting = 'disk-timeout'; Ac = 20; Dc = 10; Label = 'Disk off' }
)

$oldPreference = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$failed = 0
try {
    foreach ($change in $changes) {
        foreach ($mode in @('ac', 'dc')) {
            $value = if ($mode -eq 'ac') { $change.Ac } else { $change.Dc }
            $label = "{0} ({1})" -f $change.Label, $mode.ToUpper()
            if (-not $PSCmdlet.ShouldProcess($label, "$value minutes")) {
                continue
            }

            & powercfg /change ("{0}-{1}" -f $change.Setting, $mode) $value 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) {
                Write-Ok ("{0}: {1} min" -f $label, $value)
            } else {
                Write-Warn ("{0}: powercfg exited with {1}" -f $label, $LASTEXITCODE)
                $failed++
            }
        }
    }

    if ($failed -gt 0) {
        throw "$failed power setting(s) could not be applied."
    }

    $active = (& powercfg /getactivescheme 2>&1 | Out-String).Trim()
    Write-Info "Active scheme: $active"
    Write-Info 'Battery charge thresholds are set in Lenovo Vantage, not here.'
} finally {
    $ErrorActionPreference = $oldPreference
}
