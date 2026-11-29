# AGENTS.md

Operating notes for AI agents working in this repository and on this machine.

## Context

- Host: Lenovo ThinkPad T440p (`20AN006NUS`), i5-4300M, 16 GB RAM, 512 GB SSD,
  Intel HD 4600 + NVIDIA GT 730M, 1920x1080, TPM 1.2 (not 2.0).
- OS: Windows 11 Pro 26H2 build 26300.10075, UEFI/GPT, unsupported hardware.
- Shell: Windows PowerShell 5.1 for scripts. DSH is usually elevated, but verify with
  `Test-Admin` before an HKLM write: a medium-integrity session must be re-launched
  elevated through UAC. PowerShell 7.7 is installed as an MSIX app and is the Windows
  Terminal default. fzf, zoxide, Clink, and PSFzf are installed for PowerShell, Git Bash,
  and CMD.
- This repo is the source of truth; installed files are copies. Shell/desktop tuning
  details live in `docs/windows-tuning.md`.

## Ground rules

1. Read `README.md`, `docs/drivers.md`, and `docs/windows-tuning.md` before changing
   system state.
2. Prefer the scripts here over ad-hoc commands. Keep them idempotent, compatible with
   Windows PowerShell 5.1, and `-WhatIf`-aware.
3. Back up anything you overwrite into `backups/<timestamp>/` (use `Backup-File`).
4. Never commit secrets or tokens. `logs/`, `reports/`, and `backups/` stay ignored.
5. Do not disable Defender, the firewall, Secure Boot, or Windows Update.
6. Do not force-install graphics or chipset drivers. Driver changes go through Lenovo
   System Update or Windows Update; document exceptions in `docs/drivers.md`.
7. Driver work needs a reboot; do not assume changes are live before then.
8. Never accept the Synaptics control panel's "uninstall driver" prompt. Decline it and
   repair/reboot instead; the driver is live on this machine, so the prompt is a trap.
9. Remove personally identifiable information (PII) before documenting anything: real
   names, email addresses, usernames, hostnames, serial numbers, IP/MAC addresses,
   account IDs, and absolute user paths. Use placeholders such as `<user>`,
   `example.com`, and relative paths. Commit identity belongs in `.git/config`, not in
   tracked files.

## Useful commands

```powershell
.\scripts\Get-MachineReport.ps1          # current hardware/tool state
.\bootstrap.ps1 -WhatIf                  # preview every change
.\bootstrap.ps1                          # apply (elevated)
.\scripts\Install-Packages.ps1 -Set Core
.\scripts\Install-ShellConfig.ps1        # Git Bash, Clink, fzf/zoxide checks
.\scripts\Remove-Bloatware.ps1 -WhatIf   # preview Appx removals
.\scripts\Disable-OneDrive.ps1 -WhatIf   # preview OneDrive disable
.\scripts\Set-DriverUpdatePolicy.ps1 -WhatIf  # preview the Windows Update driver block
.\scripts\Remove-LogiLDAStartup.ps1 -WhatIf   # preview the stale rundll cleanup
.\scripts\Set-Touchpad.ps1 -WhatIf       # preview Synaptics settings
```

## Traps

- `winget` returned `0x8A150001` in the old sandboxed DSH shell; the current shell has
  full access and works. `Get-AppxPackage` used to be denied for the same reason.
- The machine PATH already contains `C:\Program Files\Git\cmd`, but the DSH process
  inherited an older environment. Use the full path `C:\Program Files\Git\cmd\git.exe`
  or restart DSH; do not "fix" PATH by duplicating the entry.
- `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProductName` still says
  "Windows 10 Pro"; trust `DisplayVersion` (`26H2`) and `CurrentBuild` (`26300`).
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
- NVIDIA 398.36 (`24.21.13.9836`, `nvlddmkm.sys` built 2018-06-24) caused the
  2026-11-29 `0x1E` boot loop. The GT 730M is disabled (`ConfigFlags=1`) and the
  `oem11.inf` package is kept; do not re-enable the device or reinstall 398.36. 425.31 is
  the only candidate replacement. See `docs/incidents/2026-11-29-nvidia-boot-loop.md`.
- Windows Update driver installs are blocked by policy (`SearchOrderConfig=0`,
  `ExcludeWUDriversInQualityUpdate=1`; `scripts/Set-DriverUpdatePolicy.ps1`). Quality and
  security updates still install; do not "restore" those two values in a repair pass.
- A driver with no files on disk is not a dead driver: Windows Update reinstalled 398.36
  at 08:06 after it had been removed at 04:26. Never conclude "leftover metadata, safe"
  without a controlled test install.
- The stale `Logitech Download Assistant` Run value (rundll32 + missing `LogiLDA.dll`) was
  removed on 2026-11-30 by `scripts/Remove-LogiLDAStartup.ps1`, which exports the Run key
  first. If a Logitech installer recreates it, re-run that script; never delete the
  legitimate `Logi Download Assistant` value.
- `reg.exe` rejects PowerShell drive paths: `reg export HKLM:\...` returns
  `ERROR: Invalid key name`. Convert to `HKLM\...` first (the LogiLDA script does).
- The Synaptics touchpad control panel works after the reboot even though
  `ACPI\LEN0036` still reports the `i8042prt` service and the class `UpperFilters` looks
  blank. Never accept its uninstall prompt. Its `AutomationId` numbers change between
  opens; find sliders by `RangeValuePattern` maximum (224/20/78) and use arrow keys,
  not `SetValue`, before pressing 确定.
- `Remove-Bloatware.ps1` will always report `0x80073CFA` for Windows SystemApps
  `Microsoft.Windows.PeopleExperienceHost` and `Microsoft.XboxGameCallableUI`; they are
  excluded from the list on purpose.
- PSFzf does not change key bindings on import. The profile must call
  `Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r' -GitKeyBindings`.
  `$MaximumHistoryCount` caps at 32,767, not 32,768.
- If `winget source update` hangs on `cdn.winget.microsoft.com`, the machine prefers
  broken IPv6 for Microsoft's CDN. Prefer IPv4 with
  `netsh interface ipv6 set prefixpolicy ::ffff:0:0/96 45 4`; this is a machine-level
  change and is not applied by the repo.
- Windows Update offers **ThinkPad T440p System Firmware 2.55**, older than the installed
  BIOS 2.56. Exclude it; do not downgrade the firmware.

## Commit style

Imperative subject (72 characters or less), blank line, body explaining why. Commit
with the identity configured in `.git/config`; never hardcode a personal name or email
in tracked files.

## Open work

- After a driver or Windows build change, re-run `scripts\Set-Touchpad.ps1` and sign
  out/back in; re-run `Get-MachineReport.ps1` to confirm the device list is clean.
- Decide on WSL2 + Ubuntu (see README roadmap).
- Decide whether to add Office or LibreOffice; the user deferred document apps.
- Consider a scheduled `Get-MachineReport` snapshot for change tracking.
