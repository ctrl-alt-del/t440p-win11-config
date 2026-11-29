#Requires -Version 5.1
<#
.SYNOPSIS
Removes the preinstalled consumer apps that are not useful on this work machine.

.DESCRIPTION
Removes a fixed list of Store apps for the current user and, unless -UsersOnly is
used, also removes their provisioned packages so a new profile does not get them back.
The list deliberately keeps the inbox tools that are actually useful (Store, Terminal,
Notepad, Paint, Calculator, Photos, Camera, Snipping Tool, Media Player, codecs and
runtimes).

Every removal is guarded by ShouldProcess, so -WhatIf shows the full plan first. The
script is idempotent: packages that are already absent are reported as such.

.PARAMETER UsersOnly
Do not touch provisioned packages. Use this when you want the apps gone for the current
profile only.

.PARAMETER Additional
Extra package names to remove, for example 'Microsoft.SomeApp'.

.EXAMPLE
.\scripts\Remove-Bloatware.ps1 -WhatIf

.EXAMPLE
.\scripts\Remove-Bloatware.ps1
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$UsersOnly,
    [string[]]$Additional = @()
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

# Keep this list in sync with the bloatware section of docs/windows-tuning.md.
# Microsoft.Windows.PeopleExperienceHost and Microsoft.XboxGameCallableUI are Windows
# SystemApps; Windows refuses per-user removal (0x80073CFA), so they are not listed.
$targets = @(
    'Clipchamp.Clipchamp',
    'Microsoft.BingNews',
    'Microsoft.BingSearch',
    'Microsoft.BingWeather',
    'Microsoft.GamingApp',
    'Microsoft.GetHelp',
    'Microsoft.Getstarted',
    'Microsoft.MicrosoftOfficeHub',
    'Microsoft.MicrosoftSolitaireCollection',
    'Microsoft.MixedReality.Portal',
    'Microsoft.OutlookForWindows',
    'Microsoft.PowerAutomateDesktop',
    'Microsoft.SkypeApp',
    'Microsoft.StartExperiencesApp',
    'Microsoft.Teams',
    'MSTeams',
    'Microsoft.Todos',
    'Microsoft.WindowsCommunicationsApps',
    'Microsoft.WindowsFeedbackHub',
    'Microsoft.Windows.DevHome',
    'Microsoft.WidgetsPlatformRuntime',
    'Microsoft.YourPhone',
    'Microsoft.ZuneVideo',
    'Microsoft.Xbox.TCUI',
    'Microsoft.XboxGamingOverlay',
    'Microsoft.XboxIdentityProvider',
    'Microsoft.XboxSpeechToTextOverlay',
    'MicrosoftCorporationII.QuickAssist',
    'MicrosoftWindows.Client.WebExperience',
    'MicrosoftWindows.CrossDevice',
    'Microsoft.549981C3F5F10',
    'Microsoft.OneConnect'
)

$targets = @($targets + $Additional | Sort-Object -Unique)

Write-Section 'Bloatware removal'
Write-Info "Mode:       $(if ($WhatIfPreference) { 'preview (-WhatIf)' } else { 'apply' })"
Write-Info "Packages:   $($targets.Count) candidates"
Write-Info "Scope:      $(if ($UsersOnly) { 'current user only' } else { 'current user + provisioned' })"

$removed = 0
$previewed = 0
$alreadyGone = 0
$failed = New-Object System.Collections.Generic.List[string]

foreach ($name in $targets) {
    $packages = @(Get-AppxPackage -Name $name -ErrorAction SilentlyContinue)
    if ($packages.Count -eq 0) {
        $alreadyGone++
        continue
    }

    foreach ($package in $packages) {
        if ($PSCmdlet.ShouldProcess($package.PackageFullName, 'Remove Appx package')) {
            try {
                Remove-AppxPackage -Package $package.PackageFullName -ErrorAction Stop
                Write-Ok "Removed $($package.Name)"
                $removed++
            } catch {
                Write-Warn "Could not remove $($package.Name): $($_.Exception.Message)"
                $failed.Add($package.Name)
            }
        } else {
            $previewed++
        }
    }
}

if (-not $UsersOnly) {
    if (-not (Test-Admin)) {
        Write-Warn 'Not elevated: skipping provisioned packages. Re-run from an elevated shell to remove them.'
    } elseif ($PSVersionTable.PSEdition -eq 'Core') {
        Write-Warn 'Provisioned packages need Windows PowerShell 5.1; skipping that pass.'
        Write-Info 'Run: powershell.exe -NoProfile -File scripts\Remove-Bloatware.ps1'
    } else {
        try {
            $provisioned = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $targets -contains $_.DisplayName })
        } catch {
            Write-Warn "Could not query provisioned packages: $($_.Exception.Message)"
            $provisioned = @()
        }
        foreach ($package in $provisioned) {
            if ($PSCmdlet.ShouldProcess($package.PackageName, 'Remove provisioned package')) {
                try {
                    Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null
                    Write-Ok "Removed provisioned $($package.DisplayName)"
                    $removed++
                } catch {
                    Write-Warn "Could not remove provisioned $($package.DisplayName): $($_.Exception.Message)"
                    $failed.Add($package.DisplayName)
                }
            } else {
                $previewed++
            }
        }
    }
}

Write-Section 'Bloatware summary'
Write-Info "Removed:     $removed"
Write-Info "Previewed:   $previewed"
Write-Info "Already gone: $alreadyGone"
if ($failed.Count -gt 0) {
    Write-Warn "Failed:      $($failed.Count) ($($failed -join ', '))"
    throw "$($failed.Count) package(s) could not be removed. See the warnings above."
}
if ($WhatIfPreference) {
    Write-Info 'Preview only. Re-run without -WhatIf to remove the listed packages.'
} else {
    Write-Ok 'No selected bloatware remains.'
}
