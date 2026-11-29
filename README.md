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

Known gaps:

- **Graphics are nearly there.** Windows Update installed the Intel HD 4600 driver;
  the NVIDIA GT 730M driver is installed but needs one restart. Until then the discrete
  GPU still reports error 10.
- **One device still missing a driver:** the Intel chipset SMBus controller
  (`PCI\VEN_8086&DEV_8C22`). The other eight devices were resolved by Windows Update on
  2026-11-29. See [docs/drivers.md](docs/drivers.md).
- **No WSL distro**, and PowerShell 7 is installed as an MSIX app (App Execution Alias)
  rather than under `C:\Program Files\PowerShell`.
- **Git is on the machine PATH but not in the current DSH session**, which inherited an
  environment from before Git was installed. A fresh shell (or a DSH restart) resolves it.
- **Winget works from an elevated shell.** Under the old DSH sandbox it failed with
  `0x8A150001`; the current agent shell has full access and works.
- Set your Git identity in `.git/config` (repository-local) or your global Git
  configuration. The tracked template deliberately contains no personal identity.

## Layout

| Path | Purpose |
| --- | --- |
| `bootstrap.ps1` | Idempotent entry point; runs the steps below in order. |
| `scripts/Register-DeveloperPath.ps1` | Adds 7-Zip, Python, VS Code, dotnet tools, and npm global tools to the user PATH when needed; Git is normally already on the machine PATH. |
| `scripts/Install-PowerShellProfile.ps1` | Installs `config/powershell/...` to `$PROFILE` (with backup). |
| `scripts/Install-TerminalSettings.ps1` | Installs `config/windows-terminal/settings.json` (with backup). |
| `scripts/Install-GitConfig.ps1` | Installs `config/git/gitconfig` as `~/.gitconfig` (with backup). |
| `scripts/Install-Packages.ps1` | `winget import` of the manifests in `packages/`. |
| `scripts/Set-PowerSettings.ps1` | AC/DC display, sleep, hibernate, and disk timeouts. |
| `scripts/Get-MachineReport.ps1` | Writes `reports/machine-report.md` with hardware, devices, tools. |
| `config/` | Source of truth for profile, terminal, and git settings. |
| `docs/drivers.md` | Missing devices and the driver plan. |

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

- User PATH: `C:\Program Files\7-Zip` and the Python 3.12 base/Scripts directories
  (prepended so the real interpreter wins over the WindowsApps Store alias), plus VS Code
  and dotnet tools directories once those exist.
- `$PROFILE` for Windows PowerShell 5.1 and for PowerShell 7 when it is installed.
- Windows Terminal settings: Cascadia Mono 11, 95% opacity, copy-on-select; switches the
  default profile to PowerShell 7 when `pwsh.exe` is present.
- `~/.gitconfig`: name/email, `main` default branch, long paths, aliases.
- Power timeouts: 15/5 min display, 30/15 min sleep, 120/60 min hibernate, 20/10 min
  disk on AC/DC.
- The core winget manifest: 7-Zip, PowerShell 7, VS Code, Python 3.12, ripgrep, and
  Everything.

Every step is idempotent, supports `-WhatIf`, backs up files it replaces to
`backups/<timestamp>/`, and logs to `logs/`. `logs/`, `reports/`, and `backups/` are
git-ignored.

## Manual steps

1. Run **Lenovo System Update** (already installed) as administrator and apply every
   driver/firmware update it offers.
2. Run **Windows Update** until no updates remain, including optional driver updates.
3. If the NVIDIA GPU still has an error, install the final Kepler mobile driver
   (425.31) from NVIDIA; see [docs/drivers.md](docs/drivers.md).
4. Set battery charge thresholds in **Lenovo Vantage** if desired (for example stop at
   80%); this needs the Lenovo Power Management driver first.
5. In BIOS: confirm UEFI boot, enable virtualization (VT-x/VT-d) for WSL or VMs, and set
   a supervisor password only if you want one.

## Conventions

- Windows PowerShell 5.1 is the baseline; scripts must run there without extra modules.
- Scripts use `[CmdletBinding(SupportsShouldProcess)]` and honor `-WhatIf`.
- Commit messages: imperative subject, 72 characters or less, body explains why.
- No secrets, keys, tokens, or Wi-Fi passwords in this repository.

## Roadmap

- [ ] Finish the driver work: restart for NVIDIA, install the Intel chipset/SMBus
  package, and confirm the device list is clean.
- [x] Install PowerShell 7 and make it the Windows Terminal default profile.
- [x] Install the core packages from `packages/winget-core.json`.
- [ ] Add WSL2 + Ubuntu, or document why not.
- [ ] Decide whether to disable hibernation/fast startup on this SSD.
- [ ] Add a scheduled `Get-MachineReport` snapshot for change tracking.
