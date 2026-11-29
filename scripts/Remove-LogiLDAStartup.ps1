#Requires -Version 5.1
<#
.SYNOPSIS
Removes the stale LogiLDA startup value that shows a rundll dialog at sign-in.

.DESCRIPTION
A Logitech uninstall left this value under HKLM\...\Run:

    Logitech Download Assistant = rundll32.exe C:\Windows\System32\LogiLDA.dll,LogiFetch

The DLL is gone, so Explorer shows "The module ... could not be found" after every
sign-in. The value is cosmetic and never blocks boot, but it is safe to remove once the
whole Run key has been exported.

The script exports the affected key to backups/<timestamp>/ with reg.exe before deleting
anything, deletes only the known stale value, and reports (without touching) any other
value that references LogiLDA.dll. The legitimate "Logi Download Assistant" value that
starts C:\Program Files\LogiDownloadAssistant\... must never be deleted and is checked
at the end.

.PARAMETER RemoveAppPaths
Also delete the orphan App Paths\LogiLDA.dll keys (HKLM and WOW6432Node). They only
contain Path = C:\Windows\system32 and serve nothing once the DLL is gone.

.PARAMETER BackupRoot
Directory for the .reg exports. Default: backups\<timestamp> in the repository.

.EXAMPLE
.\scripts\Remove-LogiLDAStartup.ps1 -WhatIf

.EXAMPLE
.\scripts\Remove-LogiLDAStartup.ps1

.EXAMPLE
.\scripts\Remove-LogiLDAStartup.ps1 -RemoveAppPaths
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$RemoveAppPaths,
    [string]$BackupRoot
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

Write-Section 'Stale LogiLDA startup value'
Write-Info "Mode:       $(if ($WhatIfPreference) { 'preview (-WhatIf)' } else { 'apply' })"

if (-not $WhatIfPreference -and -not (Test-Admin)) {
    throw 'The stale value is under HKLM; run this from an elevated shell.'
}
if ($WhatIfPreference -and -not (Test-Admin)) {
    Write-Warn 'Not elevated: this preview can list the affected values but cannot remove them.'
}

$keys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'
)

$staleName = 'Logitech Download Assistant'
$stalePattern = 'LogiLDA\.dll'
$legitimateName = 'Logi Download Assistant'

if (-not $BackupRoot) {
    $BackupRoot = Join-Path (Get-RepoRoot) (Join-Path 'backups' (Get-Date -Format 'yyyyMMdd-HHmmss'))
}

function Get-RunValueMap {
    param([string]$Key)
    $map = @{}
    $item = Get-ItemProperty -LiteralPath $Key -ErrorAction SilentlyContinue
    if ($null -eq $item) {
        return $map
    }
    foreach ($property in $item.PSObject.Properties) {
        if ($property.Name -like 'PS*') {
            continue
        }
        $map[$property.Name] = [string]$property.Value
    }
    return $map
}

function ConvertTo-RegExePath {
    # reg.exe rejects PowerShell's "HKLM:\..." form; it needs "HKLM\..." or the
    # HKEY_* names. Convert before every export so a backup cannot silently fail.
    param([string]$Key)
    if ($Key -match '^(HKLM|HKCU|HKCR|HKU|HKCC):\\(.+)$') {
        $hive = $Matches[1]
        $rest = $Matches[2]
        $map = @{
            HKLM = 'HKEY_LOCAL_MACHINE'
            HKCU = 'HKEY_CURRENT_USER'
            HKCR = 'HKEY_CLASSES_ROOT'
            HKU  = 'HKEY_USERS'
            HKCC = 'HKEY_CURRENT_CONFIG'
        }
        return ('{0}\{1}' -f $map[$hive], $rest)
    }
    return $Key
}

function Export-RegistryKey {
    param([string]$Key, [string]$Destination)
    $folder = Split-Path -Parent $Destination
    if (-not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }
    $regExe = Join-Path $env:SystemRoot 'System32\reg.exe'
    if (-not (Test-Path -LiteralPath $regExe)) {
        $regExe = 'reg.exe'
    }
    $nativeKey = ConvertTo-RegExePath -Key $Key
    & $regExe export $nativeKey $Destination /y | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "reg export failed for $Key (exit code $LASTEXITCODE); nothing was removed."
    }
    Write-Info "Backup: $Destination"
}

function Get-BackupFile {
    param([string]$Key)
    $leaf = ($Key -replace ':\\', '-' -replace '\\', '-') + '.reg'
    return (Join-Path $BackupRoot $leaf)
}

$removals = New-Object System.Collections.Generic.List[object]
$references = New-Object System.Collections.Generic.List[object]
$legitimateBefore = $false

foreach ($key in $keys) {
    $values = Get-RunValueMap -Key $key
    foreach ($name in $values.Keys) {
        $data = $values[$name]
        if ($name -ieq $legitimateName -and $data -match 'LogiDownloadAssistant') {
            $legitimateBefore = $true
        }
        if ($name -ieq $staleName) {
            if ($data -match $stalePattern) {
                $removals.Add([pscustomobject]@{ Key = $key; Name = $name; Data = $data })
                Write-Warn "Found stale value: $key\$name"
            } else {
                Write-Warn "Value $key\$name no longer references LogiLDA.dll; leaving it alone."
            }
        } elseif ($name -ine $legitimateName -and $data -match $stalePattern) {
            $references.Add([pscustomobject]@{ Key = $key; Name = $name; Data = $data })
            Write-Warn "Value $key\$name also references LogiLDA.dll; leaving it alone."
        }
    }
}

$exported = @{}
foreach ($removal in $removals) {
    if ($exported.ContainsKey($removal.Key)) {
        # Key already exported in this run.
    } elseif ($PSCmdlet.ShouldProcess($removal.Key, 'Export Run key before removal')) {
        Export-RegistryKey -Key $removal.Key -Destination (Get-BackupFile -Key $removal.Key)
        $exported[$removal.Key] = $true
    }

    if ($PSCmdlet.ShouldProcess("$($removal.Key)\$($removal.Name)", 'Remove stale startup value')) {
        Remove-ItemProperty -LiteralPath $removal.Key -Name $removal.Name -Force
        $after = (Get-RunValueMap -Key $removal.Key)
        if ($after.ContainsKey($removal.Name)) {
            throw "The stale value $($removal.Name) is still present under $($removal.Key)."
        }
        Write-Ok "Removed $($removal.Name) from $($removal.Key)"
    }
}

if ($removals.Count -eq 0) {
    Write-Ok 'No stale LogiLDA startup value is present; nothing to remove.'
}

if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run') {
    $runValues = Get-RunValueMap -Key 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'
    if ($runValues.ContainsKey($legitimateName)) {
        Write-Ok "Kept the legitimate '$legitimateName' startup value."
    } elseif ($legitimateBefore) {
        Write-Warn "'$legitimateName' was present earlier and is now missing; check it before rebooting."
    }
}

if ($RemoveAppPaths) {
    $appPathKeys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\LogiLDA.dll',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\LogiLDA.dll'
    )
    foreach ($key in $appPathKeys) {
        if (-not (Test-Path -LiteralPath $key)) {
            continue
        }
        if ($PSCmdlet.ShouldProcess($key, 'Export and remove orphan App Paths key')) {
            $file = Join-Path $BackupRoot (($key -replace ':\\', '-' -replace '\\', '-') + '.reg')
            Export-RegistryKey -Key $key -Destination $file
            Remove-Item -LiteralPath $key -Recurse -Force
            Write-Ok "Removed orphan App Paths key $key"
        }
    }
} else {
    Write-Info 'App Paths\LogiLDA.dll keys were left in place; use -RemoveAppPaths to delete them.'
}

if ($references.Count -gt 0) {
    Write-Warn ("{0} other value(s) reference LogiLDA.dll and were left untouched; review them by hand." -f $references.Count)
}

if ($WhatIfPreference) {
    Write-Info 'Preview only. Re-run without -WhatIf to export the key and remove the value.'
} else {
    Write-Ok 'The rundll dialog will not appear after the next sign-in or reboot.'
}
