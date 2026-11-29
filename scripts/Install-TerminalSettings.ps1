#Requires -Version 5.1
<#
.SYNOPSIS
Installs the curated Windows Terminal settings.

.DESCRIPTION
Copies config/windows-terminal/settings.json into the Windows Terminal LocalState folder.
The existing file is backed up first. When pwsh.exe is installed the settings gain a
PowerShell 7 profile and it becomes the default; otherwise Windows PowerShell stays the
default.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

$source = Join-Path (Get-RepoRoot) 'config\windows-terminal\settings.json'
$packageDir = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState'
$target = Join-Path $packageDir 'settings.json'

$ps5Guid = '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}'
$pwshGuid = '{574e775e-4f2a-5b96-ac1e-a2962a402336}'

Write-Section 'Windows Terminal'

if (-not (Test-Path -LiteralPath $packageDir)) {
    Write-Warn 'Windows Terminal is not installed; skipping.'
    return
}

$content = Get-Content -LiteralPath $source -Raw

if (Test-CommandExists -Name 'pwsh') {
    $settings = $content | ConvertFrom-Json
    $profiles = @($settings.profiles.list)

    if (-not ($profiles | Where-Object { $_.guid -eq $pwshGuid })) {
        $profiles += [pscustomobject]@{
            commandline = 'pwsh.exe'
            guid        = $pwshGuid
            hidden      = $false
            name        = 'PowerShell 7'
        }
    }

    $settings.profiles.list = $profiles
    $settings.defaultProfile = $pwshGuid
    $content = $settings | ConvertTo-Json -Depth 10
    Write-Info 'PowerShell 7 found: it becomes the default profile after a restart.'
} else {
    Write-Info 'PowerShell 7 not found: Windows PowerShell stays the default profile.'
}

$temp = [System.IO.Path]::GetTempFileName()
try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($temp, $content, $utf8)
    Install-RepoFile -Source $temp -Destination $target
} finally {
    Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
}

Write-Info 'Restart Windows Terminal to apply the settings.'
