#Requires -Version 5.1
<#
.SYNOPSIS
Adds the developer directories this machine needs to the user PATH.

.DESCRIPTION
Only adds directories that exist and are missing from both the machine and user PATH.
Git is normally on the machine PATH already; VS Code and dotnet tools appear later.
Idempotent and safe to re-run after installing new tools.

.PARAMETER Remove
Removes the managed entries from the user PATH instead of adding them.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Remove
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

$pythonRoot = Join-Path $env:LOCALAPPDATA 'Programs\Python'
$pythonDirs = @()
if (Test-Path -LiteralPath $pythonRoot) {
    $pythonDirs = @(Get-ChildItem -LiteralPath $pythonRoot -Directory -Filter 'Python3*' |
        Sort-Object Name -Descending |
        ForEach-Object { $_.FullName })
}

$candidates = @(
    @{ Label = 'Git'; Path = Join-Path $env:ProgramFiles 'Git\cmd' },
    @{ Label = 'VS Code'; Path = Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin' },
    @{ Label = 'dotnet global tools'; Path = Join-Path $env:USERPROFILE '.dotnet\tools' },
    @{ Label = 'npm global tools'; Path = Join-Path $env:USERPROFILE 'AppData\Roaming\npm' },
    @{ Label = '7-Zip'; Path = Join-Path $env:ProgramFiles '7-Zip' },
    @{ Label = 'Sublime Merge'; Path = Join-Path $env:ProgramFiles 'Sublime Merge' },
    @{ Label = 'Everything'; Path = Join-Path $env:ProgramFiles 'Everything' }
)
foreach ($dir in $pythonDirs) {
    $candidates += @{ Label = 'Python'; Path = $dir }
    $candidates += @{ Label = 'Python scripts'; Path = (Join-Path $dir 'Scripts') }
}

Write-Section 'Developer PATH'

$changed = 0
foreach ($candidate in $candidates) {
    if (-not (Test-Path -LiteralPath $candidate.Path)) {
        Write-Info ("{0}: not present ({1})" -f $candidate.Label, $candidate.Path)
        continue
    }

    if ($Remove) {
        $result = Remove-UserPathEntry -Path $candidate.Path
        switch ($result) {
            'Removed' {
                Write-Ok "Removed from user PATH: $($candidate.Path)"
                $changed++
            }
            'WouldRemove' {
                Write-Info "Would remove: $($candidate.Path)"
                $changed++
            }
            default {
                Write-Info "Not on the user PATH: $($candidate.Path)"
            }
        }
        continue
    }

    $scope = Test-PathEntryPresent -Path $candidate.Path
    if ($scope) {
        Write-Info ("{0}: already on the {1} PATH" -f $candidate.Label, $scope)
        continue
    }

    $result = Add-UserPathEntry -Path $candidate.Path -Prepend:($candidate.Label -like 'Python*')
    switch ($result) {
        'Added' {
            Write-Ok "Added to user PATH: $($candidate.Path)"
            if (($env:Path -split ';') -notcontains $candidate.Path) {
                if ($candidate.Label -like 'Python*') {
                    $env:Path = $candidate.Path.TrimEnd('\') + ';' + $env:Path
                } else {
                    $env:Path = $env:Path.TrimEnd(';') + ';' + $candidate.Path
                }
            }
            $changed++
        }
        'WouldAdd' {
            Write-Info "Would add: $($candidate.Path)"
            $changed++
        }
    }
}

if ($changed -eq 0) {
    Write-Info 'No PATH changes needed.'
} else {
    Write-Info "Open a new shell (or run 'refresh-path') to pick up the change."
}
