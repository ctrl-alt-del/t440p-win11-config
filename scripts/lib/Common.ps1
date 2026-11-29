# Shared helpers for the t440p-win11-config scripts.
# Compatible with Windows PowerShell 5.1. Dot-source from scripts/ as:
#   . "$PSScriptRoot\lib\Common.ps1"

$script:RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

# DSH and long-lived shells can inherit a stale PATH. Rebuild it from the persisted
# machine and user values so scripts see tools installed after the shell started.
$env:Path = (@(
    [Environment]::GetEnvironmentVariable('Path', 'Machine'),
    [Environment]::GetEnvironmentVariable('Path', 'User')
) | Where-Object { $_ }) -join ';'

function Get-RepoRoot {
    return $script:RepoRoot
}

function Write-Section {
    param([Parameter(Mandatory = $true)][string]$Title)
    Write-Host ''
    Write-Host "== $Title ==" -ForegroundColor Cyan
}

function Write-Info {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host "  [info] $Message" -ForegroundColor Gray
}

function Write-Ok {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host "  [ok]   $Message" -ForegroundColor Green
}

function Write-Warn {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host "  [warn] $Message" -ForegroundColor Yellow
}

function Write-Fail {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host "  [fail] $Message" -ForegroundColor Red
}

function Test-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-CommandExists {
    param([Parameter(Mandatory = $true)][string]$Name)
    return [bool](Get-Command -Name $Name -ErrorAction SilentlyContinue)
}

function Test-SameFileContent {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$OtherPath
    )
    if (-not (Test-Path -LiteralPath $Path) -or -not (Test-Path -LiteralPath $OtherPath)) {
        return $false
    }
    $left = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    $right = (Get-FileHash -LiteralPath $OtherPath -Algorithm SHA256).Hash
    return $left -eq $right
}

function Backup-File {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Name
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        return $null
    }

    $leaf = if ($Name) { $Name } else { Split-Path -Leaf $Path }
    $folder = Join-Path (Get-RepoRoot) (Join-Path 'backups' (Get-Date -Format 'yyyyMMdd-HHmmss'))
    if (-not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }

    $destination = Join-Path $folder $leaf
    Copy-Item -LiteralPath $Path -Destination $destination -Force
    return $destination
}

function Install-RepoFile {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$Source,
        [Parameter(Mandatory = $true)][string]$Destination
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        throw "Source file not found: $Source"
    }
    if (Test-SameFileContent -Path $Source -OtherPath $Destination) {
        Write-Info "Already current: $Destination"
        return
    }
    if (-not $PSCmdlet.ShouldProcess($Destination, "Install from $Source")) {
        return
    }

    $backup = Backup-File -Path $Destination
    if ($backup) {
        Write-Info "Backup: $backup"
    }

    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    Copy-Item -LiteralPath $Source -Destination $Destination -Force
    Write-Ok "Installed: $Destination"
}

function Get-UserPathEntries {
    $raw = [Environment]::GetEnvironmentVariable('Path', 'User')
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return @()
    }
    return @($raw -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

function Test-PathEntryPresent {
    param([Parameter(Mandatory = $true)][string]$Path)

    $target = [Environment]::ExpandEnvironmentVariables($Path).TrimEnd('\')
    foreach ($scope in @('Machine', 'User')) {
        $raw = [Environment]::GetEnvironmentVariable('Path', $scope)
        if ([string]::IsNullOrWhiteSpace($raw)) {
            continue
        }
        foreach ($entry in ($raw -split ';')) {
            if ([string]::IsNullOrWhiteSpace($entry)) {
                continue
            }
            if ([Environment]::ExpandEnvironmentVariables($entry).TrimEnd('\') -ieq $target) {
                return $scope
            }
        }
    }
    return $null
}

function Add-UserPathEntry {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [switch]$Prepend
    )

    if (-not $PSCmdlet.ShouldProcess('User PATH', "Add '$Path'")) {
        return 'WouldAdd'
    }

    $entries = @(Get-UserPathEntries)
    if ($Prepend) {
        $newValue = (@($Path.TrimEnd('\')) + $entries) -join ';'
    } else {
        $newValue = (@($entries) + $Path.TrimEnd('\')) -join ';'
    }
    [Environment]::SetEnvironmentVariable('Path', $newValue, 'User')
    Send-EnvironmentChange
    return 'Added'
}

function Remove-UserPathEntry {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([Parameter(Mandatory = $true)][string]$Path)

    $target = [Environment]::ExpandEnvironmentVariables($Path).TrimEnd('\')
    $entries = @(Get-UserPathEntries)
    $remaining = @($entries | Where-Object {
        [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') -ine $target
    })

    if ($remaining.Count -eq $entries.Count) {
        return 'Absent'
    }
    if (-not $PSCmdlet.ShouldProcess('User PATH', "Remove '$Path'")) {
        return 'WouldRemove'
    }

    [Environment]::SetEnvironmentVariable('Path', ($remaining -join ';'), 'User')
    Send-EnvironmentChange
    return 'Removed'
}

function Send-EnvironmentChange {
    try {
        if (-not ('T440pConfig.NativeMethods' -as [type])) {
            Add-Type -Namespace T440pConfig -Name NativeMethods -MemberDefinition @'
[DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
'@
        }
        $result = [UIntPtr]::Zero
        [void][T440pConfig.NativeMethods]::SendMessageTimeout(
            [IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 5000, [ref]$result)
    } catch {
        Write-Warn "Could not broadcast the environment change: $($_.Exception.Message)"
    }
}
