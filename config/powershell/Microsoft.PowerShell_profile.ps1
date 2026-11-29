# Profile for Windows PowerShell 5.1 and PowerShell 7+.
# Installed by scripts/Install-PowerShellProfile.ps1 from t440p-win11-config.
# Keep this file compatible with Windows PowerShell 5.1: no external modules.

$MaximumHistoryCount = 32767

if (Get-Module -ListAvailable -Name PSReadLine) {
    Import-Module PSReadLine -ErrorAction SilentlyContinue

    try {
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd -BellStyle None
        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
        Set-PSReadLineKeyHandler -Key Ctrl+d -Function DeleteCharOrExit
    } catch {
        # PSReadLine 2.0 on Windows PowerShell 5.1 lacks a few of these options.
    }

    if ((Get-Command Set-PSReadLineOption).Parameters.ContainsKey('PredictionSource')) {
        try {
            Set-PSReadLineOption -PredictionSource History -PredictionViewStyle ListView
        } catch {
            # Prediction needs PSReadLine 2.1+.
        }
    }
}

# Fuzzy history and directory jumping, when the optional tools are present.
if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $env:FZF_DEFAULT_OPTS = '--height 40% --layout=reverse --border --info=inline'

    if (Get-Module -ListAvailable -Name PSFzf) {
        Import-Module PSFzf -ErrorAction SilentlyContinue
        try {
            Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r' -GitKeyBindings
        } catch {
            # Older PSFzf releases may not expose every option.
        }
    } else {
        # Fallback: keep Ctrl+R useful even without PSFzf.
        Set-PSReadLineKeyHandler -Chord Ctrl+r -Function ReverseSearchHistory -ErrorAction SilentlyContinue
    }
}

if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    Invoke-Expression (& zoxide init powershell | Out-String)
}

function Reload-Profile {
    . $PROFILE
}

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
}

function Test-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-ChildItemForce {
    Get-ChildItem -Force @args
}

Set-Alias -Name reload -Value Reload-Profile -Force
Set-Alias -Name refresh-path -Value Update-SessionPath -Force
Set-Alias -Name ll -Value Get-ChildItemForce -Force
