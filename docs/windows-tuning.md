# Windows tuning notes

Decisions and the small, reversible changes that make this T440p pleasant to use. Keep
this file updated when a setting is changed by hand; the scripts are the source of truth
for anything they install.

## Shells

### PowerShell 5.1 and PowerShell 7

`config/powershell/Microsoft.PowerShell_profile.ps1` is installed to both
`Documents\WindowsPowerShell` and `Documents\PowerShell` by
`scripts/Install-PowerShellProfile.ps1`.

What it provides:

- History of 32,767 entries (`$MaximumHistoryCount`; 32,768 is rejected by PSReadLine).
- Up/Down arrow search the history for the current prefix.
- `Ctrl+r` opens fzf history search (`Fzf Reverse History Select`).
- `Ctrl+t` opens fzf file/provider completion.
- `Ctrl+g` opens fzf git status (PSFzf `-GitKeyBindings`).
- `zoxide` integration: `z <partial path>` jumps to a frequently used directory.
- `ll`, `reload`, `refresh-path`, `Test-Admin`, `Get-ChildItemForce`.

PSFzf is imported only when `fzf.exe` is on PATH. `Import-Module PSFzf` alone does not
change the key bindings; the profile must also call:

```powershell
Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' `
    -PSReadlineChordReverseHistory 'Ctrl+r' -GitKeyBindings
```

If `Ctrl+r` still runs `ReverseSearchHistory`, check that the profile imported PSFzf and
that `fzf.exe` is on PATH, then open a new shell (`reload` in an existing one).

### Git Bash

`config/git-bash/bashrc` and `bash_profile` are installed to `~` by
`scripts/Install-ShellConfig.ps1` (step "Shell configuration" in `bootstrap.ps1`). They
provide:

- 32,768-line history with `histappend`.
- fzf key bindings via `eval "$(fzf --bash)"`.
- `zoxide` via `eval "$(zoxide init bash)"`.
- A git-branch prompt and `ll`, `la`, `gs`, `gd`, `gl` aliases.

Git Bash picks these up in a new terminal. In the DSH shell the inherited PATH can be
stale; `Common.ps1` rebuilds it, but already-running Git Bash processes keep their old
environment.

### CMD

Clink 1.9.37 is installed at `C:\Program Files (x86)\clink\clink.bat` and registered as
the `cmd.exe` AutoRun. `scripts/Install-ShellConfig.ps1` sets:

```text
clink set history.max_lines 32768
clink set history.shared True
```

Clink's own fuzzy history is available with `Ctrl+r`; it also enables persistent history
across CMD sessions.

## Sublime Text and Sublime Merge

Installed with winget:

- Sublime Text 4 (`SublimeHQ.SublimeText.4`), CLI `subl`.
- Sublime Merge 2136 (`SublimeHQ.SublimeMerge`), CLI `smerge` at
  `C:\Program Files\Sublime Merge\smerge.exe`.

`scripts/Register-DeveloperPath.ps1` adds `C:\Program Files\Sublime Merge` to the user
PATH. Sublime Text is per-user, so its `subl.exe` lives under
`%LOCALAPPDATA%\Microsoft\WinGet\Packages\SublimeHQ.SublimeText.4_*`. Both are usable
without a license; buy a license if the nag screen matters.

## OneDrive

`scripts/Disable-OneDrive.ps1` stops the client, removes the per-user `Run` entry and the
`StartupApproved` flag, hides the Explorer navigation node, and sets these policies:

```text
HKLM\Software\Policies\Microsoft\Windows\OneDrive
    DisableFileSyncNGSC = 1
    DisableFileSync     = 1
```

The local OneDrive folder and its files are not touched. To re-enable:

1. Delete the two policy values.
2. Re-create the OneDrive startup entry (or start OneDrive from the Start menu).
3. Remove `HKCU\Software\Classes\CLSID\{018D5C66-4533-4307-9B53-224DE2ED1FE6}`'s
   `System.IsPinnedToNameSpaceTree` value.

`-Uninstall` additionally runs `OneDriveSetup.exe /uninstall`. That removes the client,
not the files.

## Preinstalled apps

`scripts/Remove-Bloatware.ps1` removes a fixed list of consumer apps for the current user
and (unless `-UsersOnly` is used) the matching provisioned packages. It deliberately
keeps Store, Terminal, PowerShell, VS Code, Notepad, Paint, Calculator, Photos, Camera,
Snipping Tool, Media Player, codecs, and runtimes.

Two Windows SystemApps refuse per-user removal with `0x80073CFA`:

- `Microsoft.Windows.PeopleExperienceHost`
- `Microsoft.XboxGameCallableUI`

They are inert once the user-facing apps are gone and are therefore not in the removal
list. Do not treat their presence as a failure.

Removed apps can be reinstalled from the Store or with `winget install <id>`. The
`OfficeHub` package only advertised Office; it is not Microsoft Office itself.

## Touchpad

Windows Update installed the Synaptics Pointing Device 19.0.17.115 (`oem16.inf`) plus
the Synaptics SMBus driver 19.0.17.115 (`oem17.inf`). The device is still enumerated as
`ACPI\LEN0036` on the PS/2 port (`i8042prt`); the `SynTP` filter is not loaded yet, so
the Synaptics control panel currently reports:

> 无法连接至 Synaptics 定点装置驱动程序... 现在要卸载 Synaptics 驱动程序吗？

**Do not click Yes in that dialog.** It uninstalls the driver. Starting the `SynTP`
service by hand creates `HKCU\Software\Synaptics\SynTPEnh`, but it does **not** make the
control panel connect: the class key's `UpperFilters` is still blank and the device
remains on `i8042prt`. The pending reboot is what applies the INF's
`SynPS2_AddReg.HW` (`UpperFilters=SynTP`) and binds the filter. Do not hand-edit the
class filters to shortcut this.

After the reboot, tune for a MacBook-like feel:

- Tap-to-click on, tap-and-drag on, no edge tapping.
- Two-finger scrolling on, natural direction (content follows fingers), momentum on.
- Pinch zoom on; three-finger tap = middle click if available.
- Palm check on (medium-high), sensitivity medium-high, no accidental edge motion.
- Disable "disable touchpad when typing" if it causes missed clicks.

The Synaptics 19.x control panel stores per-user settings under
`HKCU\Software\Synaptics\SynTP*`; the exact value names are created when the panel first
connects. Do not guess registry names: open the panel after the reboot, change one
setting at a time, and export the key before scripting it.

## Lessons learned

- Windows Update can install a driver that needs a restart even when the device already
  reports `Status OK`; `CM_PROB_NEED_RESTART` is not a failure.
- The Synaptics control panel's "cannot connect" dialog offers to uninstall the driver.
  Decline it and reboot instead.
- `Get-AppxPackage` removals of SystemApps fail per-user by design; keep them out of
  automated lists.
- `$MaximumHistoryCount = 32768` is out of range for PSReadLine; use 32,767.
- PSFzf needs `Set-PsFzfOption`; importing the module alone leaves `Ctrl+r` unchanged.
- The WindowsApps `python.exe` is a 0-byte Store alias. Prepend the real Python directory
  to PATH instead of appending it.
- PowerShell 7 from winget is an MSIX app, not `C:\Program Files\PowerShell\7`.
- Do not install the Windows Update "System Firmware 2.55" package; BIOS 2.56 is newer.
