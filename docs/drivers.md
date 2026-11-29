# Drivers and firmware

The 2026-11-28 install left nine devices reporting errors and both GPUs on Microsoft
Basic Display Adapter. By 2026-11-29 Windows Update had installed the Intel HD 4600,
NVIDIA GT 730M, Bluetooth, fingerprint, card reader, Management Engine, AMT serial,
Intel CPPC, Lenovo Power Management, Synaptics touchpad, and Synaptics SMBus drivers.
After the 2026-11-29 reboot `Get-PnpDevice -Status Error` is clean: the NVIDIA device
started and the Synaptics filter is live.

## Missing devices

| Device | Hardware ID | Driver / package | Status (2026-11-29) |
| --- | --- | --- | --- |
| Intel HD Graphics 4600 | `PCI\VEN_8086&DEV_0416` | Intel HD Graphics (Haswell) via Windows Update | Installed |
| NVIDIA GeForce GT 730M | `PCI\VEN_10DE&DEV_1290` | NVIDIA 24.21.13.9836 via Windows Update | Installed, active |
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

1. Confirm `Get-PnpDevice -Status Error` is clean. If a device reappears after a Windows
   update, install the matching Lenovo/Windows Update package and restart if asked.
2. **Lenovo System Update** (already installed) - run it periodically for Lenovo
   firmware and utilities. No chipset package is needed for the SMBus device.
3. **Windows Update** - check optional driver updates, but skip the System Firmware 2.55
   offer (see below).
4. **NVIDIA 425.31** manually only if Windows Update's driver later fails to start. The
   installer is `425.31-notebook-win10-64bit-international-whql.exe` from NVIDIA. On
   Windows 11 it may need a compatibility-mode run.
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
- The NVIDIA 398.36 package listed in Programs and Features is leftover metadata. It
  has no matching driver files and does not support this build; do not try to "repair"
  it.
- Battery charge thresholds require Lenovo Vantage plus the Power Management driver.
  The installed battery (`45N1779`) is at about 88% of design capacity.
- The fingerprint reader is a swipe sensor (Validity 138A:0017); Windows Hello support
  is limited on Windows 11. Treat it as optional.
