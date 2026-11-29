# t440p-win11-config

Setup notes and bootstrap scripts for this ThinkPad T440p running Windows 11 Pro.
The goal is a reproducible, low-maintenance developer machine: one command to restore
the settings and tools that matter, plus a written record of the hardware quirks.

## Machine

| Component | Detail |
| --- | --- |
| Model | Lenovo ThinkPad T440p (`20AN006NUS`) |
| CPU | Intel Core i5-4300M, 2 cores / 4 threads, 2.6 GHz |
| RAM | 16 GB DDR3L-1600 (2 x 8 GB Corsair `CT8G3S160BM.M16FED`) |
| Storage | 512 GB SSD (Transcend `TS512GMTS430S`), C: 476 GB |
| Graphics | Intel HD Graphics 4600 + NVIDIA GeForce GT 730M |
| Display | 14-inch, 1920 x 1080 |
| Battery | `45N1779`, 73.4 Wh design / 64.6 Wh full charge (~88% health) |
| Firmware | UEFI + GPT, BIOS `GLETA2WW` 2.56 |
| OS | Windows 11 Pro 26H2, build 26300.10075, activated |
| TPM | TPM 1.2 (STMicroelectronics) - Windows 11 requires 2.0, so it was installed with a bypass |

## Current state

Installed 2026-11-28. Working: activation, Defender, Node.js 26.5.0 + npm 12.2.3 +
pnpm, Git 2.56.1, Windows Terminal 1.25, Chrome/Edge/Firefox, Lenovo System Update,
and the core toolchain from `packages/winget-core.json`: PowerShell 7.7.0 (MSIX),
Python 3.12.10, VS Code 1.148.0, 7-Zip 26.06, ripgrep 16.0.0, Everything 1.4.1.

The interactive shell is set up for PowerShell 5.1/7, Git Bash, and CMD:
fzf 0.75.0, zoxide 0.10.0, Clink 1.9.37, PSFzf 2.7.12, with `Ctrl+r` fuzzy history,
`Ctrl+t` file completion, and `z` directory jumping. Sublime Text 4 and Sublime Merge
2136 are installed (`subl`, `smerge`). Debloating removed 44 consumer packages, and
OneDrive sync is disabled by policy, and the stale Logitech `LogiLDA.dll` sign-in popup
was removed; see [docs/windows-tuning.md](docs/windows-tuning.md).

Known gaps:

- **Drivers:** the Intel HD 4600 is the active display driver. The NVIDIA GT 730M is
  **disabled** because driver 398.36 (`24.21.13.9836`) caused the 2026-11-29 `0x1E` boot
  loop, and Windows Update driver installs are blocked by
  `scripts/Set-DriverUpdatePolicy.ps1`. See
  [docs/incidents/2026-11-29-nvidia-boot-loop.md](docs/incidents/2026-11-29-nvidia-boot-loop.md).
- **Touchpad is tuned.** Synaptics Pointing Device 19.0.17.115 and its control panel
  work after the restart. `scripts/Set-Touchpad.ps1` reproduces the MacBook-like
  tap/scroll/palm settings; see [docs/windows-tuning.md](docs/windows-tuning.md).
- **No WSL distro**, and PowerShell 7 is installed as an MSIX app (App Execution Alias)
  rather than under `C:\Program Files\PowerShell`.
- **Git is on the machine PATH but not in the current DSH session**, which inherited an
  environment from before Git was installed. A fresh shell (or a DSH restart) resolves it.
- **Winget works from an elevated shell.** Under the old DSH sandbox it failed with
  `0x8A150001`; the current agent shell has full access and works.
- Set your Git identity in `.git/config` (repository-local) or your global Git
  configuration. The tracked template deliberately contains no personal identity.
- Office is not installed; the request to add document apps was deferred.

## Layout

| Path | Purpose |
| --- | --- |
| `bootstrap.ps1` | Idempotent entry point; runs the steps below in order. |
| `scripts/Register-DeveloperPath.ps1` | Adds 7-Zip, Python, VS Code, Sublime Merge, Everything, and dotnet/npm tools to the user PATH when needed; Git is normally already on the machine PATH. |
| `scripts/Install-PowerShellProfile.ps1` | Installs `config/powershell/...` to `$PROFILE` (with backup). |
| `scripts/Install-TerminalSettings.ps1` | Installs `config/windows-terminal/settings.json` (with backup). |
| `scripts/Install-ShellConfig.ps1` | Installs Git Bash startup files, sets Clink history, and checks fzf/zoxide. |
| `scripts/Remove-Bloatware.ps1` | Removes the listed consumer Appx packages (current user and provisioned). |
| `scripts/Disable-OneDrive.ps1` | Stops OneDrive, removes startup, and disables sync by policy; optional uninstall. |
| `scripts/Set-DriverUpdatePolicy.ps1` | Blocks Windows Update driver installs; `-Revert` restores them. |
| `scripts/Remove-LogiLDAStartup.ps1` | Exports the Run key, then removes the stale `LogiLDA.dll` sign-in value. |
| `scripts/Set-Touchpad.ps1` | Applies the tuned Synaptics touchpad values under HKCU (tap, scroll, palm, gestures). |
| `scripts/Install-GitConfig.ps1` | Installs `config/git/gitconfig` as `~/.gitconfig` (with backup). |
| `scripts/Install-Packages.ps1` | `winget import` of the manifests in `packages/`. |
| `scripts/Set-PowerSettings.ps1` | AC/DC display, sleep, hibernate, and disk timeouts. |
| `scripts/Get-MachineReport.ps1` | Writes `reports/machine-report.md` with hardware, devices, tools. |
| `config/` | Source of truth for profile, terminal, git, and Git Bash settings. |
| `docs/drivers.md` | Device status and the driver plan. |
| `docs/windows-tuning.md` | Shell, OneDrive, bloatware, Sublime, startup cleanup, and touchpad notes. |
| `docs/incidents/2026-11-29-nvidia-boot-loop.md` | The `0x1E` incident: evidence, root cause, do-nots, verified state. |

## Quick start

From an elevated PowerShell window:

```powershell
Set-ExecutionPolicy -Scope Process RemoteSigned -Force
.\bootstrap.ps1 -WhatIf     # preview
.\bootstrap.ps1             # apply
```

If Windows marks the repository as downloaded (for example after unzipping), clear the
mark once with `Get-ChildItem -Recurse | Unblock-File`.

Then install drivers per [docs/drivers.md](docs/drivers.md) and reboot.

To refresh a single area:

```powershell
.\scripts\Install-PowerShellProfile.ps1
.\scripts\Install-Packages.ps1 -Set Core
.\scripts\Get-MachineReport.ps1
```

## What bootstrap changes

- User PATH: `C:\Program Files\7-Zip`, the Python 3.12 base/Scripts directories
  (prepended so the real interpreter wins over the WindowsApps Store alias), Sublime
  Merge, Everything, plus VS Code and dotnet tools directories once those exist.
- `$PROFILE` for Windows PowerShell 5.1 and for PowerShell 7 when it is installed:
  32,767-line history, Up/Down prefix search, fzf (`Ctrl+r`, `Ctrl+t`), zoxide.
- Git Bash `~/.bashrc` and `~/.bash_profile`: 32,768-line history, fzf, zoxide, aliases.
- CMD: Clink AutoRun with 32,768-line shared history.
- Windows Terminal settings: Cascadia Mono 11, 95% opacity, copy-on-select; switches the
  default profile to PowerShell 7 when `pwsh.exe` is present.
- `~/.gitconfig`: name/email, `main` default branch, long paths, aliases.
- Power timeouts: 15/5 min display, 30/15 min sleep, 120/60 min hibernate, 20/10 min
  disk on AC/DC.
- The core winget manifest: 7-Zip, PowerShell 7, VS Code, Python 3.12, ripgrep, and
  Everything.
- Consumer Appx packages from the blocklist, and OneDrive startup/sync disabled.
- Windows Update driver installs blocked (`SearchOrderConfig=0`,
  `ExcludeWUDriversInQualityUpdate=1`) and the stale LogiLDA `Run` value removed after a
  `reg export` backup; skip with `-SkipDriverPolicy` or `-SkipLogiLdaStartup`.
- Synaptics touchpad settings when the driver is present (skip with `-SkipTouchpad`).
- `reports/machine-report.md` unless `-SkipReport` is used.

Every step is idempotent, supports `-WhatIf`, backs up files it replaces to
`backups/<timestamp>/`, and logs to `logs/`. `logs/`, `reports/`, and `backups/` are
git-ignored.

## Manual steps

1. **Display:** the Intel HD 4600 is the active GPU; the NVIDIA GT 730M is disabled after
   the 398.36 `0x1E` boot loop. Confirm with `Get-PnpDevice -Class Display` (expected:
   NVIDIA `Disabled`) and `Get-PnpDevice -Status Error` (expected: no output). Do not
   re-enable the NVIDIA device without a replacement driver ready.
2. **Sign-in popup:** the stale `LogiLDA.dll` startup value was removed on 2026-11-30 by
   `.\scripts\Remove-LogiLDAStartup.ps1` (it exports the Run key to `backups/` first). If a
   Logitech installer ever recreates the popup, re-run the script; never delete the
   `Logi Download Assistant` value.
3. After a driver or Windows build change, re-run `.\scripts\Set-Touchpad.ps1` and sign
   out/back in. Do not accept the Synaptics panel's offer to uninstall the driver.
4. Run **Lenovo System Update** (already installed) periodically for firmware and
   Lenovo-specific packages. Windows Update no longer offers drivers; quality and
   security updates still install.
5. Run **Windows Update** until no updates remain, but **skip System Firmware 2.55**:
   the installed BIOS is 2.56, so that offer is a downgrade.
6. If the NVIDIA GPU is needed later, install the final Kepler mobile driver (425.31)
   manually and test 2-3 reboots; never reinstall 398.36. See
   [docs/drivers.md](docs/drivers.md).
7. Set battery charge thresholds in **Lenovo Vantage** if desired (for example stop at
   80%); this needs the Lenovo Power Management driver first.
8. In BIOS: confirm UEFI boot, enable virtualization (VT-x/VT-d) for WSL or VMs, and set
   a supervisor password only if you want one.

## Conventions

- Windows PowerShell 5.1 is the baseline; scripts must run there without extra modules.
- Scripts use `[CmdletBinding(SupportsShouldProcess)]` and honor `-WhatIf`.
- Commit messages: imperative subject, 72 characters or less, body explains why.
- No secrets, keys, tokens, or Wi-Fi passwords in this repository.

## Roadmap

- [x] Finish the driver work: Synaptics is live and the touchpad is tuned by
  `scripts/Set-Touchpad.ps1`; the NVIDIA 398.36 crasher is disabled.
- [x] Block Windows Update driver installs and record the 2026-11-29 NVIDIA boot loop in
  [docs/incidents/2026-11-29-nvidia-boot-loop.md](docs/incidents/2026-11-29-nvidia-boot-loop.md).
- [x] Install PowerShell 7 and make it the Windows Terminal default profile.
- [x] Install the core packages from `packages/winget-core.json`.
- [x] Add the shell layer (fzf, zoxide, Clink, PSFzf) for PowerShell, Git Bash, and CMD.
- [x] Remove the consumer Appx bloat and disable OneDrive sync.
- [x] Install Sublime Text 4 and Sublime Merge.
- [ ] Add document apps (Office or LibreOffice) if the deferral is lifted.
- [ ] Add WSL2 + Ubuntu, or document why not.
- [ ] Decide whether to disable hibernation/fast startup on this SSD.
- [ ] Add a scheduled `Get-MachineReport` snapshot for change tracking.
