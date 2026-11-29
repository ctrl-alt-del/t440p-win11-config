# AGENTS.md

Operating notes for AI agents working in this repository and on this machine.

## Context

- Host: Lenovo ThinkPad T440p (`20AN006NUS`), i5-4300M, 16 GB RAM, 512 GB SSD,
  Intel HD 4600 + NVIDIA GT 730M, 1920x1080, TPM 1.2 (not 2.0).
- OS: Windows 11 Pro 26H2 build 26300.10075, UEFI/GPT, unsupported hardware.
- Shell: Windows PowerShell 5.1 for scripts (DSH runs elevated). PowerShell 7.7 is
  installed as an MSIX app and is the Windows Terminal default.
- This repo is the source of truth; installed files are copies.

## Ground rules

1. Read `README.md` and `docs/drivers.md` before changing system state.
2. Prefer the scripts here over ad-hoc commands. Keep them idempotent, compatible with
   Windows PowerShell 5.1, and `-WhatIf`-aware.
3. Back up anything you overwrite into `backups/<timestamp>/` (use `Backup-File`).
4. Never commit secrets or tokens. `logs/`, `reports/`, and `backups/` stay ignored.
5. Do not disable Defender, the firewall, Secure Boot, or Windows Update.
6. Do not force-install graphics or chipset drivers. Driver changes go through Lenovo
   System Update or Windows Update; document exceptions in `docs/drivers.md`.
7. Driver work needs a reboot; do not assume changes are live before then.

## Useful commands

```powershell
.\scripts\Get-MachineReport.ps1          # current hardware/tool state
.\bootstrap.ps1 -WhatIf                  # preview every change
.\bootstrap.ps1                          # apply (elevated)
.\scripts\Install-Packages.ps1 -Set Core
```

## Traps

- `winget` returned `0x8A150001` in the old sandboxed DSH shell; the current shell has
  full access and works. `Get-AppxPackage` used to be denied for the same reason.
- The machine PATH already contains `C:\Program Files\Git\cmd`, but the DSH process
  inherited an older environment. Use the full path `C:\Program Files\Git\cmd\git.exe`
  or restart DSH; do not "fix" PATH by duplicating the entry.
- `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProductName` still says
  "Windows 10 Pro"; trust `DisplayVersion` (`26H2`) and `CurrentBuild` (`26300`).
- NVIDIA 398.36 registry entries are leftovers: there is no `nvlddmkm.sys`, and both
  display adapters are on Microsoft Basic Display Adapter.
- `powercfg /batteryreport` and `Get-WindowsOptionalFeature` need an elevated shell.
- Windows Terminal rewrites `settings.json`; close it before editing by hand.
- TPM is 1.2 only (STM), so feature updates may be refused. Keep a Windows install USB handy.
- If a script here is rejected as "not digitally signed" even though `Get-ExecutionPolicy`
  is `RemoteSigned`, check `icacls <repo>`: a `Low Mandatory Level` label inherited from a
  sandboxed session makes PowerShell treat local files as downloaded. Repair with
  `icacls <repo> /setintegritylevel (OI)(CI)Medium`.
- `Win32_PnPEntity.ConfigManagerErrorCode` returns strings such as `CM_PROB_FAILED_INSTALL`
  on this build; prefer `Get-PnpDevice` and its `Status`/`Problem` properties.
- PowerShell 7 is an MSIX (`Microsoft.PowerShell_7.7.0.0_x64__8wekyb3d8bbwe`), exposed
  only through `%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe`; there is no
  `C:\Program Files\PowerShell\7\pwsh.exe`, so do not test for that path.
- `%LOCALAPPDATA%\Microsoft\WindowsApps\python.exe` is a Store execution alias and
  shadows a real Python install. `scripts/Register-DeveloperPath.ps1` prepends
  `...\Programs\Python\Python312` (and `Scripts`) ahead of `WindowsApps`.
- `winget import` can report a package as installed while an MSI step failed; the first
  Python 3.12 install lacked `Lib`/`Scripts` and `sys.prefix` pointed at the repo.
  Verify `python -c "import json"` and repair with the cached installer
  (`python-3.12.10-amd64.exe /repair /passive /norestart`) if it breaks.
- Windows Update offers **ThinkPad T440p System Firmware 2.55**, older than the installed
  BIOS 2.56. Exclude it; do not downgrade the firmware.

## Commit style

Imperative subject (72 characters or less), blank line, body explaining why. Commit
with the identity configured in `.git/config`; never hardcode a personal name or email
in tracked files.


## Open work

- Restart to finish the NVIDIA GT 730M driver, then install the Intel chipset/SMBus
  package and re-run `Get-MachineReport.ps1`; only the SMBus controller should remain.
- Decide on WSL2 + Ubuntu (see README roadmap).
- Consider a scheduled `Get-MachineReport` snapshot for change tracking.
