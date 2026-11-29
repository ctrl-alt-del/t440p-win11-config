#Requires -Version 5.1
<#
.SYNOPSIS
Installs the repository's git configuration as ~/.gitconfig.

.DESCRIPTION
The existing ~/.gitconfig is backed up before being replaced. The file contains default
branch, long-path support, aliases, and credential helper settings; it deliberately does
not contain a personal identity.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

$source = Join-Path (Get-RepoRoot) 'config\git\gitconfig'
$target = Join-Path $env:USERPROFILE '.gitconfig'

Write-Section 'Git configuration'
Install-RepoFile -Source $source -Destination $target
Write-Info 'Set user.name and user.email in ~/.gitconfig or .git/config; this repository ships no identity.'
