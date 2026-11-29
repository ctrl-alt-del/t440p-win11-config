# 2026-11-29 - NVIDIA 398.36 caused a `0x1E` boot loop

The machine stopped booting with `KMODE_EXCEPTION_NOT_HANDLED (0x1E)` after a Windows
Update driver pass. Five kernel dumps point at the NVIDIA GeForce GT 730M driver 398.36
(`24.21.13.9836`, `nvlddmkm.sys`) on every crashed stack. Disabling the NVIDIA device
restored a normal boot. The original analysis lives in an untracked rescue archive; this
file keeps the lesson in the repository.

## Two separate problems

| Problem | Cause | Impact | Fix |
| --- | --- | --- | --- |
| `LogiLDA.dll not found` rundll dialog | Stale `HKLM\...\Run` value `Logitech Download Assistant` -> `rundll32.exe LogiLDA.dll,LogiFetch`; the DLL is gone | Cosmetic, appears at sign-in, never blocks boot | Fixed 2026-11-30: only that value deleted (`scripts/Remove-LogiLDAStartup.ps1`) |
| `0x1E` boot loop | NVIDIA display driver 398.36 | BSOD, Startup Repair cannot fix it | Disable the NVIDIA device (done); block Windows Update drivers |

## Lesson learned (read this first)

A driver package that is **not currently loaded is not a driver package that cannot be
reinstalled**. At 04:26 the machine was on Microsoft Basic Display Adapter, with no
`nvlddmkm.sys` on disk, and the earlier documentation concluded the NVIDIA 398.36
package was "leftover metadata". Windows Update then installed the same
`24.21.13.9836` package at 08:06, and the `0x1E` crash came back. The correct rule is:

- judge a driver by a controlled install and 2-3 reboots, not by whether its files are
  currently present;
- before letting Windows Update touch drivers on this machine, block the driver channel
  (`scripts/Set-DriverUpdatePolicy.ps1` - applied 2026-11-30);
- the 01:23 dump proves the NVIDIA bug predates every DSH session on this machine; the
  setup session only reintroduced the driver after it had been removed.

## Timeline (local +08)

| Time | Event | Evidence |
| --- | --- | --- |
| 11-28 | Windows 11 installed; both GPUs on Microsoft Basic Display Adapter | machine report |
| 01:23 | Dump `112926-7578-01.dmp` - `0x1E`, NVIDIA 398.36 | predates the setup session, which started 04:00:40 |
| 04:00 | DSH setup session starts | `session log` |
| 04:26 | Microsoft Basic Display Adapter; no `nvlddmkm` files; "leftover metadata" conclusion | machine report at 04:26 |
| 08:06 | Windows Update installs 9 drivers, including NVIDIA GT 730M `24.21.13.9836` | WU driver pass |
| 08:58 | Dump `112926-6187-01.dmp`, same signature | last `0x1E` recorded in the System log |
| 10:44 | Rundll session: 23 read-only calls, no change made; log truncated at 10:50 | `session log` |
| 10:52, 10:57 | Dumps `112926-6234-01.dmp`, `112926-6078-01.dmp` | same signature |
| 22:05 | WinRE: `chkdsk` clean, `DISM /RevertPendingActions` succeeded, `SrtTrail` cloud step `0x32` = `ERROR_NOT_SUPPORTED` | `SrtTrail.txt` |
| 22:04 | Dump `112926-6171-01.dmp` after the WinRE reboot | same signature |
| 22:53 | NVIDIA device disabled - normal boot restored | user report |
| 11-30 00:50 | Stale `Logitech Download Assistant` Run value removed after `reg export`; the legitimate value was kept | one-off elevated run, verified |

## Minidump evidence

All five dumps share the same signature:

- bugcheck `0x1E`, parameters `0xffffffffc0000005, 0x0, 0x8, 0x0` - a NULL-address
  execute access violation;
- `nvlddmkm.sys` version `24.21.13.9836` = NVIDIA 398.36, `TimeDateStamp 0x5b2fbada`
  (2018-06-24), `SizeOfImage 0x10bb000`;
- identical NVIDIA stack offsets: `+0x37e46c`, `+0x9239e0`, `+0x1f4f2b`, `+0x1f52d6`,
  `+0x733d30`, `+0xd22ea`, `+0x923a7c`;
- RIP in `ntoskrnl.exe`: `+0x4fcc80` in four dumps, `+0x4fd130` in the 01:23 dump.

| Dump | Crash time | Size | SHA-256 |
| --- | --- | --- | --- |
| `112926-7578-01.dmp` | 01:23 | 591,466 B | `019ab1473ea7d07e2d1504e01ea1941ec0c1ec440ff351ce6a3330f444257abd` |
| `112926-6187-01.dmp` | 08:58 | 1,110,107 B | `52c333c56d18a7a4c729784b10593dfab68761715cbc99ad299fa668ed1e6b7a` |
| `112926-6234-01.dmp` | 10:52 | 1,694,346 B | `4dbdced14a669a16d83e4be078e81adf889a5d10c82e8951b86ee65c6787b47d` |
| `112926-6078-01.dmp` | 10:57 | 1,042,959 B | `22d3e2e4c7af7a8a4a3c7e87e1669f21b6a8e60d8e1827f7b7672c12093b4db2` |
| `112926-6171-01.dmp` | 22:04 | 1,062,680 B | `08f8fb57ca9c244674a138a9f41c1b81eeb8e6c2ed58eeccb5d8148fbec6d353` |

Provenance of the underlying archive (hashes pin the bytes without committing them):

| File | SHA-256 |
| --- | --- |
| rescue report | `99318a7aafdd7fac883c0251570b9273748a659aacda19883c4804c1b0a8bc93` |
| rescue handoff | `dea75540cc9f547782e9960d65059127b38569fc7f7151238870408a863bd543` |
| setup session log (compressed) | `ef3ebe206d6809310ea1a7a35640daace8d4ff29e62a8faa5236b098cafd29c6` |
| rundll session log (compressed) | `6c16637f96832bc6a70077ede26b8f0cbc74d8e55875a3f70c0dc0a84514777a` |

## What not to do

1. **Never install or re-enable NVIDIA 398.36** (`24.21.13.9836`). If the GPU is
   genuinely needed, 425.31 is the only Kepler-era candidate; test it with 2-3 reboots
   and disable the device again if `0x1E` returns.
2. **Do not remove the Windows Update driver block** without a replacement driver ready.
   Quality and security updates are unaffected; only drivers are held back.
3. **Do not delete the legitimate `Logi Download Assistant` Run value.** Only
   `Logitech Download Assistant` points at the missing `LogiLDA.dll`.
4. **Do not run** `bootrec /fixmbr`, `/fixboot`, `diskpart clean`, `format`, or Reset
   before the data is backed up. BitLocker is off, so the SSD can be pulled if needed.
5. **Do not accept** the Synaptics control panel's offer to uninstall its driver.
6. **Do not read `SrtTrail` `0x32` as a successful repair**: it is `ERROR_NOT_SUPPORTED`
   (the cloud step could not run), and Startup Repair did not fix the boot.
7. Do not delete `oem11.inf` while the device is disabled: keeping the package is
   reversible, and the Windows Update block prevents an automatic reinstall.

## State verified on 2026-11-30

Checked from the DSH session on 2026-11-30, partly read-only and partly through a
one-off elevated run:

- `PCI\VEN_10DE&DEV_1290&SUBSYS_221D17AA&REV_A1` -> `ConfigFlags=1` (device disabled),
  service `nvlddmkm`, package `oem11.inf` retained, class driver version `24.21.13.9836`.
- Intel HD Graphics 4600 `20.19.15.5058` is the active display driver.
- `DriverSearching\SearchOrderConfig = 0` and
  `Policies\Microsoft\Windows\WindowsUpdate\ExcludeWUDriversInQualityUpdate = 1` are
  both set, so Windows Update driver installs are blocked.
- The stale `Logitech Download Assistant` Run value was **removed on 2026-11-30** after
  exporting the Run key to `backups/`; only that value was deleted. The legitimate
  `Logi Download Assistant` value is still present and must stay. The sign-in dialog is
  gone. The orphaned `App Paths\LogiLDA.dll` keys were left in place.
- The last `0x1E` in the System log is the 2026-11-29 08:58 event (ID 1001); no new
  bugcheck is recorded after the 22:53 fix.
- `pnputil` still needs an elevated shell; `reg.exe` and CIM queries work in this DSH
  session, and HKLM writes need the elevated run described above (`Test-Admin`).

## Open items

- Reboot normally 2-3 times and confirm no new `0x1E`:
  `Get-WinEvent -FilterHashtable @{LogName='System'; Id=1001} -MaxEvents 10`.
- Back up data, then run `sfc /scannow`, `DISM /Online /Cleanup-Image /RestoreHealth`,
  and `chkdsk C: /scan`.
- Optional: install NVIDIA 425.31 and test, or stay on Intel HD 4600.
- If `0x1E` returns with NVIDIA disabled, test RAM (MemTest86) and the SSD SMART data.

## Raw evidence

The minidumps, decompressed session logs, and the Linux rescue transcript are not
committed: they are binary or contain the Windows profile name and a Linux home path that
cannot be scrubbed reliably. They stay in the untracked rescue archive next to this
repository; the hashes above identify them. The sanitized analysis is this file plus
[docs/drivers.md](../drivers.md).
