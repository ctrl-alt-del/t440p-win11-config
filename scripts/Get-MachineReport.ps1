#Requires -Version 5.1
<#
.SYNOPSIS
Writes a Markdown snapshot of the machine's hardware, devices, and developer tools.

.DESCRIPTION
The report is intentionally boring and diff-friendly. It is written to
reports/machine-report.md by default (git-ignored) and printed to the console.
Works with Windows PowerShell 5.1 and needs no external modules.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$Path
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\Common.ps1"

if ([string]::IsNullOrWhiteSpace($Path)) {
    $Path = Join-Path (Get-RepoRoot) 'reports\machine-report.md'
}

function ConvertTo-MarkdownCell {
    param($Value)
    if ($null -eq $Value) {
        return ''
    }
    return (([string]$Value) -replace '\r?\n', ' ' -replace '\|', '\|').Trim()
}

function Add-MarkdownTable {
    param(
        [System.Collections.Generic.List[string]]$Lines,
        [string[]]$Headers,
        [object[]]$Rows
    )
    $Lines.Add('| ' + (($Headers | ForEach-Object { ConvertTo-MarkdownCell $_ }) -join ' | ') + ' |')
    $Lines.Add('| ' + (($Headers | ForEach-Object { '---' }) -join ' | ') + ' |')
    foreach ($row in $Rows) {
        $cells = @($row | ForEach-Object { ConvertTo-MarkdownCell $_ })
        $Lines.Add('| ' + ($cells -join ' | ') + ' |')
    }
}

function Get-ToolInfo {
    param(
        [string]$Command,
        [string]$FallbackPath,
        [string[]]$Arguments = @('--version')
    )

    $exe = $null
    if ($FallbackPath -and (Test-Path -LiteralPath $FallbackPath)) {
        $exe = $FallbackPath
    } else {
        $found = Get-Command -Name $Command -ErrorAction SilentlyContinue
        if ($found) {
            $exe = $found.Source
        }
    }

    if (-not $exe) {
        return @{ Version = 'not found'; Path = '' }
    }

    $version = ''
    try {
        $lines = @(& $exe @Arguments 2>&1 | ForEach-Object { "$_" } | Where-Object { $_.Trim() })
        if ($lines.Count -gt 0) {
            $version = $lines[0].Trim()
        }
    } catch {
        $version = ''
    }
    if ([string]::IsNullOrWhiteSpace($version)) {
        $version = 'unknown'
    }
    if ($version -match '^7-Zip\s+([0-9.]+)') {
        $version = "7-Zip $($Matches[1])"
    }
    if ($Command -eq 'python' -and ($version -match 'was not found' -or $exe -match 'WindowsApps')) {
        $version = 'Store alias only (not installed)'
    }

    return @{ Version = $version; Path = $exe }
}

$os = Get-CimInstance -ClassName Win32_OperatingSystem
$cs = Get-CimInstance -ClassName Win32_ComputerSystem
$cpu = @(Get-CimInstance -ClassName Win32_Processor) | Select-Object -First 1
$bios = Get-CimInstance -ClassName Win32_BIOS
$version = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$memory = @(Get-CimInstance -ClassName Win32_PhysicalMemory)
$disks = @(Get-CimInstance -ClassName Win32_DiskDrive)
$gpus = @(Get-CimInstance -ClassName Win32_VideoController)
$battery = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue
$volumes = @(Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })
$problemDevices = @(Get-PnpDevice -ErrorAction SilentlyContinue |
    Where-Object { $_.Status -eq 'Error' } |
    Sort-Object -Property FriendlyName, InstanceId)

$disk0 = Get-Disk -Number 0 -ErrorAction SilentlyContinue
$tpm = $null
$tpmSpec = $null
try {
    $tpm = Get-Tpm -ErrorAction Stop
    $tpmWmi = Get-CimInstance -Namespace 'root\cimv2\security\microsofttpm' -ClassName Win32_Tpm -ErrorAction SilentlyContinue
    if ($tpmWmi) {
        $tpmSpec = $tpmWmi.SpecVersion
    }
} catch {
    $tpm = $null
}

$uptime = (Get-Date) - $os.LastBootUpTime
$uptimeText = '{0}d {1}h {2}m' -f $uptime.Days, $uptime.Hours, $uptime.Minutes
$build = if ($null -ne $version.UBR) { "$($os.BuildNumber).$($version.UBR)" } else { "$($os.BuildNumber)" }
$tpmText = if ($null -eq $tpm) { 'unknown (query failed)' } elseif (-not $tpm.TpmPresent) { 'not present' } elseif ($tpmSpec) { "present, ready: $($tpm.TpmReady), spec: $tpmSpec" } else { "present, ready: $($tpm.TpmReady)" }
$firmwareText = if ($disk0) { $disk0.PartitionStyle } else { 'unknown' }

$schemeName = 'unknown'
try {
    $schemeText = (& powercfg /getactivescheme 2>&1 | Out-String).Trim()
    if ($schemeText -match '\(([^)]+)\)') {
        $schemeName = $Matches[1]
    } elseif ($schemeText) {
        $schemeName = $schemeText
    }
} catch {
    $schemeName = 'unknown'
}

$lines = New-Object System.Collections.Generic.List[string]
$lines.Add('# Machine report')
$lines.Add('')
$lines.Add("Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm zzz')")
$lines.Add("Computer:  $($cs.Name)")
$lines.Add("User:      $($env:USERDOMAIN)\$($env:USERNAME) (administrator: $(if (Test-Admin) { 'yes' } else { 'no' }))")
$lines.Add('')

$lines.Add('## System')
Add-MarkdownTable -Lines $lines -Headers @('Item', 'Value') -Rows @(
    @('OS', "$($os.Caption) $($version.DisplayVersion)"),
    @('Build', $build),
    @('Edition', $version.EditionID),
    @('Installed', $os.InstallDate.ToString('yyyy-MM-dd')),
    @('Uptime', $uptimeText),
    @('Locale', (Get-Culture).Name),
    @('Time zone', (Get-TimeZone).Id),
    @('Firmware', $firmwareText),
    @('TPM', $tpmText)
)
$lines.Add('')

$lines.Add('## Hardware')
$hardwareRows = @(
    @('Model', "$($cs.Manufacturer) $($cs.Model)"),
    @('CPU', "$($cpu.Name) ($($cpu.NumberOfCores)C/$($cpu.NumberOfLogicalProcessors)T)"),
    @('RAM', ("{0:N1} GB" -f ($cs.TotalPhysicalMemory / 1GB))),
    @('BIOS', "$($bios.SMBIOSBIOSVersion)"),
    @('Display', ("{0}x{1}" -f (($gpus | Select-Object -First 1).CurrentHorizontalResolution), (($gpus | Select-Object -First 1).CurrentVerticalResolution))),
    @('Battery', $(if ($battery) { "$($battery.Name), $($battery.EstimatedChargeRemaining)% (status $($battery.BatteryStatus))" } else { 'not detected' }))
)
foreach ($module in $memory) {
    $hardwareRows += ,@('Memory module', ("{0} GB {1} MHz {2}" -f ($module.Capacity / 1GB), $module.Speed, $module.PartNumber))
}
foreach ($gpu in $gpus) {
    $hardwareRows += ,@('GPU', "$($gpu.Name) (driver $($gpu.DriverVersion))")
}
foreach ($disk in $disks) {
    $hardwareRows += ,@('Disk', ("{0}, {1:N0} GB" -f $disk.Model, ($disk.Size / 1GB)))
}
Add-MarkdownTable -Lines $lines -Headers @('Component', 'Value') -Rows $hardwareRows
$lines.Add('')

$lines.Add('## Storage')
Add-MarkdownTable -Lines $lines -Headers @('Drive', 'Label', 'File system', 'Size (GB)', 'Free (GB)') -Rows @(
    $volumes | ForEach-Object {
        ,@($_.DriveLetter, $_.FileSystemLabel, $_.FileSystem, [math]::Round($_.Size / 1GB, 1), [math]::Round($_.SizeRemaining / 1GB, 1))
    }
)
$lines.Add('')

$lines.Add('## Devices needing attention')
if ($problemDevices.Count -eq 0) {
    $lines.Add('None: every PnP device reports a working driver.')
} else {
    Add-MarkdownTable -Lines $lines -Headers @('Device', 'Class', 'Problem', 'Instance ID') -Rows @(
        $problemDevices | ForEach-Object {
            ,@(
                $(if ($_.FriendlyName) { $_.FriendlyName } else { '(no name)' }),
                $_.Class,
                $_.Problem,
                $_.InstanceId
            )
        }
    )
    $lines.Add('')
    $lines.Add("Total: $($problemDevices.Count) device(s) reporting an error.")
}
$lines.Add('')

$lines.Add('## Developer tools')
$toolRows = @()
$toolSpecs = @(
    @{ Label = 'Git'; Command = 'git'; Fallback = 'C:\Program Files\Git\cmd\git.exe'; Args = @('--version') },
    @{ Label = 'Node.js'; Command = 'node'; Args = @('--version') },
    @{ Label = 'npm'; Command = 'npm'; Args = @('--version') },
    @{ Label = 'pnpm'; Command = 'pnpm'; Args = @('--version') },
    @{ Label = 'PowerShell 7'; Command = 'pwsh'; Args = @('--version') },
    @{ Label = 'Python'; Command = 'python'; Args = @('--version') },
    @{ Label = 'winget'; Command = 'winget'; Args = @('--version') },
    @{ Label = 'VS Code'; Command = 'code'; Args = @('--version') },
    @{ Label = 'ripgrep'; Command = 'rg'; Args = @('--version') },
    @{ Label = '7-Zip'; Command = '7z'; Args = @('i') }
)
foreach ($spec in $toolSpecs) {
    $info = Get-ToolInfo -Command $spec.Command -FallbackPath $spec.Fallback -Arguments $spec.Args
    $toolRows += ,@($spec.Label, $info.Version, $info.Path)
}
Add-MarkdownTable -Lines $lines -Headers @('Tool', 'Version', 'Path') -Rows $toolRows
$lines.Add('')

$lines.Add('## Power')
Add-MarkdownTable -Lines $lines -Headers @('Item', 'Value') -Rows @(
    @('Active scheme', $schemeName),
    @('On battery', $(if ($battery -and $battery.BatteryStatus -eq 1) { 'yes' } else { 'no (AC)' }))
)
$lines.Add('')

$lines.Add('## Notes')
$lines.Add('- Windows 11 is unsupported on this hardware: the TPM is 1.2 only (Windows 11 requires 2.0).')
$lines.Add('- The NVIDIA 398.36 entry in Programs and Features has no matching driver files.')
$lines.Add('- Run this report from an elevated shell for complete power and TPM data.')

if ($PSCmdlet.ShouldProcess($Path, 'Write machine report')) {
    $reportDir = Split-Path -Parent $Path
    if ($reportDir -and -not (Test-Path -LiteralPath $reportDir)) {
        New-Item -ItemType Directory -Path $reportDir -Force | Out-Null
    }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllLines($Path, $lines, $utf8)
    Write-Host ($lines -join [Environment]::NewLine)
    Write-Host ''
    Write-Ok "Report written to $Path"
} else {
    Write-Host ($lines -join [Environment]::NewLine)
    Write-Host ''
    Write-Info "Would write the report to $Path"
}
