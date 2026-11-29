# Drivers and firmware

The 2026-11-28 install left nine devices reporting errors and both GPUs on Microsoft
Basic Display Adapter. On 2026-11-29 Windows Update installed the Intel HD 4600,
NVIDIA GT 730M, Bluetooth, fingerprint, card reader, Management Engine, AMT serial,
Intel CPPC, and Lenovo Power Management drivers. The NVIDIA device needs one restart;
the SMBus controller still has no driver.

## Missing devices

| Device | Hardware ID | Driver / package | Status (2026-11-29) |
| --- | --- | --- | --- |
| Intel HD Graphics 4600 | `PCI\VEN_8086&DEV_0416` | Intel HD Graphics (Haswell) via Windows Update | Installed |
| NVIDIA GeForce GT 730M | `PCI\VEN_10DE&DEV_1290` | NVIDIA 24.21.13.9836 via Windows Update | Installed, restart pending |
| Intel chipset SMBus | `PCI\VEN_8086&DEV_8C22` | Intel Chipset Device Software | Still missing |
| Intel Management Engine | `PCI\VEN_8086&DEV_8C3A` | Intel ME 9.5 (Haswell) driver | Installed |
| Intel AMT serial-over-LAN | `PCI\VEN_8086&DEV_8C3D` | Intel ME / serial I/O driver | Installed |
| Realtek RTS5227 card reader | `PCI\VEN_10EC&DEV_5227` | Realtek card reader driver | Installed |
| Intel Bluetooth | `USB\VID_8087&PID_07DC` | Intel Wireless Bluetooth driver | Installed |
| Validity fingerprint sensor | `USB\VID_138A&PID_0017` | Synaptics/Validity WBF sensor driver | Installed |
| Lenovo ACPI power management | `ACPI\LEN0068` | Lenovo Power Management Driver | Installed |
| Intel DPTF | `ACPI\INT340F` | Intel CPPC / thermal framework | Installed |

## Recommended order

1. **Reboot** once to let the NVIDIA driver finish loading.
2. **Lenovo System Update** (already installed) - run as administrator and apply the
   chipset package (and anything else it still offers for this model).
3. **Windows Update** - check optional driver updates again after the reboot.
4. **NVIDIA 425.31** manually only if Windows Update's driver does not start. The
   installer is `425.31-notebook-win10-64bit-international-whql.exe` from NVIDIA. On
   Windows 11 it may need a compatibility-mode run.
5. Run `.\scripts\Get-MachineReport.ps1` and confirm the "Devices needing attention"
   table is empty (or only lists known cosmetic entries).

## Notes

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
