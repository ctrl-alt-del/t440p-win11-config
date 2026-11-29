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

## Logitech LogiLDA sign-in dialog

An earlier Logitech uninstall left this machine-wide startup value behind:

```text
HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run
    Logitech Download Assistant = rundll32.exe C:\Windows\System32\LogiLDA.dll,LogiFetch
```

`LogiLDA.dll` no longer exists on disk, so Explorer showed a modal rundll32 error at every
sign-in ("The module ... could not be found"). The entry was cosmetic and never blocked
the boot. On 2026-11-30 `scripts/Remove-LogiLDAStartup.ps1` exported the `Run` key to
`backups/<timestamp>/` and deleted only that value; the result was verified as: stale
value gone, legitimate value kept. No reboot is needed for the registry change itself.

- The separate `Logi Download Assistant` value is legitimate: it starts
  `C:\Program Files\LogiDownloadAssistant\bin\logi_download_assistant.exe`. Never delete
  it; a Logitech installer may recreate its sibling.
- The orphaned `App Paths\LogiLDA.dll` keys under `HKLM` and `WOW6432Node` are harmless and
  were left in place; `-RemoveAppPaths` deletes them too.
- If a Logitech installer recreates the stale value, re-run the script. `bootstrap.ps1`
  runs it by default and the step is idempotent.

## Touchpad

Windows Update installed the Synaptics Pointing Device 19.0.17.115 (`oem16.inf`) plus
the Synaptics SMBus driver 19.0.17.115 (`oem17.inf`). Before the restart the device
reported `CM_PROB_NEED_RESTART` and the control panel showed:

> 无法连接至 Synaptics 定点装置驱动程序... 现在要卸载 Synaptics 驱动程序吗？

**Never click Yes in that dialog.** It uninstalls the driver. The restart applies the
INF's `SynPS2_AddReg.HW` (`UpperFilters=SynTP`) and binds the filter; after the reboot
the panel connects normally. The device still lists `i8042prt` as its service and the
class key's `UpperFilters` can stay blank in the registry while `SynTP`/`SynTPEnh` run
from the SMBus side, so do not hand-edit the class filters.

After the 2026-11-29 reboot the panel works and these settings were applied and
verified live:

| Setting | Value |
| --- | --- |
| Tap-to-click, tap-and-drag | on |
| Two-finger scroll, vertical + horizontal | on |
| Natural scroll ("切换方向") | on |
| Scroll speed / momentum | 144 / 224 and 12 / 20 |
| Touch activation threshold | 28 / 78 (light) |
| Palm check | 6 / 7 (strong) |
| Pinch zoom | on |
| Three-finger tap and click | middle click |
| Four-finger tap and click | Action Center |
| Edge tap filter | on |
| Single-finger edge scroll, corner taps | off |

`scripts/Set-Touchpad.ps1` reproduces the settings by writing the per-user
`HKCU\Software\Synaptics\SynTP*` values directly; `bootstrap.ps1` runs it as the
"Touchpad" step (`-SkipTouchpad` to omit). The important values are:

```text
HKCU\Software\Synaptics\SynTP\TouchPadSMB2cTM2722
    TouchThreshold            = 28
    MomentumMotion            = 1
    MomentumMotionFriction    = 100
    PalmRT                    = 6
    TappingSpeed              = 250
    3FingerTapAction          = 4
    3FingerPressButtonAction  = 4
    2FingerTapAction          = 2
    4FingerTapAction          = 0
    EnableClickingMask        = 1023

HKCU\Software\Synaptics\SynTPEnh\ZoneConfig\TouchPadSMB2cTM2722\
  2FVertical Scrolling, 2FHorizontal Scrolling,
  Vertical Scrolling,  Horizontal Scrolling
    SliderScale               = 144   (scroll speed)
    SliderFriction            = 12    (momentum)
```

The script exports `HKCU\Software\Synaptics` to `backups/<timestamp>/` before writing.
To revert, use the panel's "恢复所有默认设置" button or import that `.reg` backup.

### Tuning the Synaptics panel from automation

The panel is an owner-drawn Win32 UI. Standard UI Automation finds the tabs, buttons,
check boxes, combo boxes, and `msctls_trackbar32` sliders, but:

- `AutomationId` values are **not stable across panel opens** (the same number can be a
  slider in one session and a static label in the next). Locate controls by
  `ControlType` plus `RangeValuePattern.Current.Maximum` (224 = scroll speed, 20 =
  momentum, 78 = activation), not by AutomationId.
- `RangeValuePattern.SetValue` changes the thumb but does not fire the control's change
  notification, so clicking 确定 does not persist it. Focus the slider and send arrow
  keys (`SendKeys '{RIGHT}'`/`'{LEFT}'`) instead; the value then survives 确定.
- Press 确定 in the Synaptics window, then 确定 in the parent `鼠标 属性` window. Only
  then are the values written to `HKCU`.

## Lessons learned

- Windows Update can install a driver that needs a restart even when the device already
  reports `Status OK`; `CM_PROB_NEED_RESTART` is not a failure.
- The Synaptics control panel's "cannot connect" dialog offers to uninstall the driver.
  Decline it and reboot instead. After the restart the panel connects normally.
- After the restart the panel connects even though the device still reports the `i8042prt`
  service and the class filter looks blank; that is expected on this model.
- Synaptics control-panel `AutomationId` numbers change between opens. Find sliders by
  their `RangeValuePattern` maximum and use arrow keys, not `SetValue`, or the change is
  discarded when 确定 closes the dialog.
- `Get-AppxPackage` removals of SystemApps fail per-user by design; keep them out of
  automated lists.
- `$MaximumHistoryCount = 32768` is out of range for PSReadLine; use 32,767.
- PSFzf needs `Set-PsFzfOption`; importing the module alone leaves `Ctrl+r` unchanged.
- The WindowsApps `python.exe` is a 0-byte Store alias. Prepend the real Python directory
  to PATH instead of appending it.
- PowerShell 7 from winget is an MSIX app, not `C:\Program Files\PowerShell\7`.
- Do not install the Windows Update "System Firmware 2.55" package; BIOS 2.56 is newer.
- `reg.exe` does not understand PowerShell drive paths. `reg export HKLM:\...` returns
  `ERROR: Invalid key name` (exit 1), so a backup step written that way aborts before it
  changes anything. Convert to `HKLM\...` first; `scripts/Remove-LogiLDAStartup.ps1`'s
  `ConvertTo-RegExePath` does exactly that.
- A sign-in dialog saying a DLL is missing is often a stale `Run` value, not a missing
  program: export the key, then delete only the value whose data names the missing file.
  Similarly named values (here `Logitech Download Assistant` vs `Logi Download Assistant`)
  can coexist, so match on both the name and the rundll32 target.
- The DSH shell is not always elevated (`whoami /groups` shows the Administrators group as
  "Group used for deny only" at medium integrity). Check `Test-Admin` before an HKLM
  write; a medium-integrity session must be re-launched elevated through UAC.
