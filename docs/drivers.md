# Drivers and firmware

The 2026-11-28 install left nine devices reporting errors and both GPUs on Microsoft
Basic Display Adapter. On 2026-11-29 Windows Update installed the Intel HD 4600, NVIDIA
GT 730M, Bluetooth, fingerprint, card reader, Management Engine, AMT serial, Intel CPPC,
Lenovo Power Management, Synaptics touchpad, and Synaptics SMBus drivers. The NVIDIA
GT 730M driver `24.21.13.9836` (NVIDIA 398.36) then caused a `0x1E` boot loop; the
device is now **disabled** and Windows Update driver installs are blocked. See
[incidents/2026-11-29-nvidia-boot-loop.md](incidents/2026-11-29-nvidia-boot-loop.md).

`Get-PnpDevice -Status Error` was clean on 2026-11-29; the Synaptics filter is live and
the Intel HD 4600 is the active display driver. Re-check the device list after any driver
or Windows build change.

## Missing devices

| Device | Hardware ID | Driver / package | Status (2026-11-29) |
| --- | --- | --- | --- |
| Intel HD Graphics 4600 | `PCI\VEN_8086&DEV_0416` | Intel HD Graphics (Haswell) via Windows Update | Installed |
| NVIDIA GeForce GT 730M | `PCI\VEN_10DE&DEV_1290` | NVIDIA 24.21.13.9836 (398.36), package `oem11.inf` kept | **Disabled** since 2026-11-29; the only driver that ever crashed |
| Intel chipset SMBus | `PCI\VEN_8086&DEV_8C22` | Synaptics SMBus Driver 19.0.17.115 (`oem17.inf`) | Installed |
| Synaptics touchpad | `ACPI\LEN0036` | Synaptics Pointing Device 19.0.17.115 (`oem16.inf`) | Installed, filter active |
| Intel Management Engine | `PCI\VEN_8086&DEV_8C3A` | Intel ME 9.5 (Haswell) driver | Installed |
| Intel AMT serial-over-LAN | `PCI\VEN_8086&DEV_8C3D` | Intel ME / serial I/O driver | Installed |
| Realtek RTS5227 card reader | `PCI\VEN_10EC&DEV_5227` | Realtek card reader driver | Installed |
| Intel Bluetooth | `USB\VID_8087&PID_07DC` | Intel Wireless Bluetooth driver | Installed |
| Validity fingerprint sensor | `USB\VID_138A&PID_0017` | Synaptics/Validity WBF sensor driver | Installed |
| Lenovo ACPI power management | `ACPI\LEN0068` | Lenovo Power Management Driver | Installed |
| Intel DPTF | `ACPI\INT340F` | Intel CPPC / thermal framework | Installed |

## Recommended order

1. Confirm `Get-PnpDevice -Status Error` is clean. If a device reappears, install the
   matching package from Lenovo System Update and restart if asked; Windows Update driver
   installs are blocked.
2. **Lenovo System Update** (already installed) - run it periodically for Lenovo
   firmware and utilities. No chipset package is needed for the SMBus device.
3. **Windows Update** - keep it current for security and quality fixes. Driver offers are
   blocked by `scripts/Set-DriverUpdatePolicy.ps1`; skip the System Firmware 2.55 offer
   (see below).
4. **NVIDIA:** keep the GT 730M disabled. Driver 398.36 (`24.21.13.9836`) caused the
   2026-11-29 `0x1E` boot loop and Windows Update driver installs are blocked. If the GPU
   is genuinely needed, install **425.31** manually
   (`425.31-notebook-win10-64bit-international-whql.exe` from NVIDIA) and test 2-3
   reboots; on Windows 11 it may need a compatibility-mode run. Never reinstall 398.36,
   and do not lift the driver block without a replacement driver ready.
5. Re-run the touchpad tune after a Synaptics driver change:
   `.\scripts\Set-Touchpad.ps1` (see [windows-tuning.md](windows-tuning.md)).
6. Run `.\scripts\Get-MachineReport.ps1` and confirm the "Devices needing attention"
   table is empty (or only lists known cosmetic entries).

## Notes

- The Synaptics control panel works after the 2026-11-29 reboot. If it ever shows
  "cannot connect to the Synaptics pointing device driver" and offers to uninstall the
  driver, **do not click Yes**; reboot or reinstall the driver from Windows Update. See
  [windows-tuning.md](windows-tuning.md) for the tuned settings.
- Windows Update also offers **ThinkPad T440p System Firmware 2.55**, which is older
  than the installed BIOS `GLETA2WW` 2.56. Do not install it; check Lenovo support for a
  newer release before flashing, and never flash from battery power.
- Windows 11 26H2 is unsupported on this hardware (TPM 1.2 only, Haswell CPU). Security
  updates should keep working, but feature updates may be refused: keep a Windows
  install USB and a copy of this repository.
- NVIDIA 398.36 is **not** leftover metadata: it is the driver that caused the
  2026-11-29 `0x1E` boot loop, and Windows Update reinstalled it after it had been
  removed. The package `oem11.inf` is kept but the device is disabled; do not re-enable
  it or "repair" 398.36. Details and dump hashes are in
  [incidents/2026-11-29-nvidia-boot-loop.md](incidents/2026-11-29-nvidia-boot-loop.md).
- Battery charge thresholds require Lenovo Vantage plus the Power Management driver.
  The installed battery (`45N1779`) is at about 88% of design capacity.
- The fingerprint reader is a swipe sensor (Validity 138A:0017); Windows Hello support
  is limited on Windows 11. Treat it as optional.
