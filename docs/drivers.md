# Drivers and firmware

The 2026-11-28 install left nine devices reporting errors, and both GPUs run on
Microsoft Basic Display Adapter. Until the drivers are installed the machine has no
hardware graphics acceleration, Bluetooth, fingerprint reader, card reader, or Lenovo
power management.

## Missing devices

| Device | Hardware ID | Driver / package |
| --- | --- | --- |
| Intel HD Graphics 4600 | `PCI\VEN_8086&DEV_0416` | Intel HD Graphics (Haswell) via Lenovo System Update or Windows Update |
| NVIDIA GeForce GT 730M | `PCI\VEN_10DE&DEV_1290` | NVIDIA 425.31, the final Kepler mobile driver |
| Intel chipset SMBus | `PCI\VEN_8086&DEV_8C22` | Intel Chipset Device Software |
| Intel Management Engine | `PCI\VEN_8086&DEV_8C3A` | Intel ME 9.5 (Haswell) driver |
| Intel AMT serial-over-LAN | `PCI\VEN_8086&DEV_8C3D` | Intel ME / serial I/O driver |
| Realtek RTS5227 card reader | `PCI\VEN_10EC&DEV_5227` | Realtek card reader driver |
| Intel Bluetooth | `USB\VID_8087&PID_07DC` | Intel Wireless Bluetooth driver |
| Validity fingerprint sensor | `USB\VID_138A&PID_0017` | Synaptics/Validity fingerprint driver |
| Lenovo ACPI power management | `ACPI\LEN0068` | Lenovo Power Management Driver |
| Intel DPTF | `ACPI\INT340F` | Intel Dynamic Platform and Thermal Framework |

## Recommended order

1. **Lenovo System Update** (already installed) - run as administrator and apply every
   driver it offers. It carries the chipset, ME, thermal, power management, and card
   reader packages for this model.
2. **Windows Update** - check for optional driver updates; it often supplies the Intel
   and NVIDIA display drivers.
3. **NVIDIA 425.31** manually if Windows Update does not offer a display driver. The
   installer is `425.31-notebook-win10-64bit-international-whql.exe` from NVIDIA. On
   Windows 11 it may need a compatibility-mode run.
4. Reboot, then run `.\scripts\Get-MachineReport.ps1` and confirm the "Devices needing
   attention" table is empty.

## Notes

- Windows 11 26H2 is unsupported on this hardware (TPM 1.2 only, Haswell CPU). Security
  updates should keep working, but feature updates may be refused: keep a Windows
  install USB and a copy of this repository.
- BIOS is `GLETA2WW` 2.56. Check Lenovo support for a newer release before flashing;
  do not flash from battery power.
- The NVIDIA 398.36 package listed in Programs and Features is leftover metadata. It
  has no matching driver files and does not support this build; do not try to "repair"
  it.
- Battery charge thresholds require Lenovo Vantage plus the Power Management driver.
  The installed battery (`45N1779`) is at about 88% of design capacity.
- The fingerprint reader is a swipe sensor (Validity 138A:0017); Windows Hello support
  is limited on Windows 11. Treat it as optional.
