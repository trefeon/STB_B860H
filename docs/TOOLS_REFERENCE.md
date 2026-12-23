# Tools Reference

> **Bahasa Indonesia:** [docs/id/TOOLS_REFERENCE.md](id/TOOLS_REFERENCE.md)

Complete catalog of every automation script, systemd unit, and diagnostic utility in this repository.

**Convention:**
- **Host PC -> STB maintenance:** Bash + native OpenSSH (`ssh stb`).
- **Serial UART / raw Windows disk / binary FDT & header parsing:** Standalone Python 3 scripts.

---

## 1. Image Download & Flashing (`tools/flash/`)

| Script | Runs On | Purpose & Usage |
|---|---|---|
| `tools/flash/download_image.sh` | Host (Bash/Git Bash) | Resolves & downloads latest Ophub Armbian `.img.gz` for B860H, verifies `.sha256` if published, and extracts `.img`. Supports `--release trixie\|bookworm`, `--kernel 6.12\|6.18`, `--board`, `--dest`, `--url`. |
| `tools/flash/flash_sd.py` | Windows Host (Admin) | Writes a raw `.img` directly to a Windows `\\.\PhysicalDriveN` MicroSD card (`python tools/flash/flash_sd.py [drive] [volume] [image]`). |
| `tools/flash/partition_usb_android.py` | Windows Host (Admin) | Partitions an 8 GB+ USB drive for Android TV testing (256 MB FAT32 `BOOT` + ext4 rootfs) and zeroes sector 0 x86 bootstrap bytes to prevent Amlogic BootROM crashes. |
| `tools/flash/flash_android_p2.py` | Windows Host (Admin) | Flashes a raw ext4 Android `system.img` directly onto partition 2 of a prepared USB flash drive. |
| `tools/flash/simg2img.py` | Host (Python 3) | Pure-Python, zero-dependency Android sparse image (`*.sparse.img`) to raw ext4 converter (`python tools/flash/simg2img.py <in.sparse> <out.raw>`). |

---

## 2. Wi-Fi, DTB, U-Boot & Kernel Patching (`tools/patch/`)

| Script | Runs On | Purpose & Usage |
|---|---|---|
| `tools/patch/ship_patch.sh` | Host -> STB (SSH) | Smart Wi-Fi/DTB deployer: installs offline bundle (`<2s`) when STB kernel matches `6.12.114-ophub`, or automatically runs `auto_patch_wifi_bt.sh` for Debian 13 Trixie / newer kernels (`--auto\|--offline\|--compile`, `--skip-dtb`, `--keep-bt`). |
| `tools/patch/auto_patch_wifi_bt.sh` | STB (root) | On-device RTL8189FS (`8189fs.ko`) compiler & scoped phantom-BT DTB patcher. Supports Debian 12/13, Linux 6.12–6.18+, Ophub & Official Armbian. Env overrides: `HEADERS_TARBALL`, `DRIVER_REPO`, `DRIVER_DIR`. |
| `tools/patch/patch_dtb.py` | Host (Python 3) | Phandle-agnostic FDT binary patcher for generic `meson-gxl-s905x-p212.dtb` (dead-eMMC flow): changes `/sdio-pwrseq` `reset-gpios` pin `85` -> `76` (`--dry-run` supported). |
| `tools/patch/patch_image_header.py` | Host (Python 3) | Patches ARM64 kernel `Image` header `text_offset` (byte offset 8) to `0x1080000` so vendor U-Boot avoids `ESR 0x96000210` TrustZone relocation crashes. |
| `tools/patch/patch_uboot.py` | Host (Python 3) | Decompresses an Armbian `.img.xz` and injects `firmware/uboot_HG680P-sdboot.bin` into bytes `0..441` and `512..EOF` while preserving the MBR partition table. |
| `tools/patch/do_dd.sh` | Linux / Git Bash | `dd` equivalent of `patch_uboot.py` for an already decompressed `Armbian_patched.img`. |
| `tools/patch/mkimage_script.py` | Host (Python 3) | Pure-Python U-Boot legacy script image packer (`mkimage -T script` equivalent). *(For live eMMC scripts, prefer compiling on the STB with native `mkimage`.)* |
| `tools/patch/set_uboot_autoboot.py` | Host (UART) | Connects over serial (`--port <COM-PORT>`) to U-Boot prompt and writes deterministic `bootcmd` to eMMC NVRAM via `saveenv`. |

---

## 3. On-Device System Services & Optimizations (`tools/system/`)

| File | Runs On | Purpose & Usage |
|---|---|---|
| `tools/system/apply_optimizations.sh` | Host -> STB (SSH) | Applies headless server tuning over SSH (BBR + fq, `schedutil`, I/O schedulers, journal cap, swap/zram policy, Bluetooth masking). |
| `tools/system/hdmi-console.sh` | STB (`/usr/local/bin/`) | Blanks framebuffer & stops `getty@tty1` when HDMI EDID is absent; unblanks & starts login prompt when a display is attached. |
| `tools/system/99-hdmi-console.rules` | STB (`/etc/udev/rules.d/`) | DRM hotplug udev trigger invoking `/usr/local/bin/hdmi-console.sh`. |
| `tools/system/hotspot-failover.sh` | STB (`/usr/local/bin/`) | Emergency AP watchdog: activates `B860H-AP` (`192.168.50.1/24` on `wlan1`) after 2 consecutive uplink ping failures and tears it down when LAN recovers. |
| `tools/system/hotspot-failover.service` / `.timer` | STB (`/etc/systemd/system/`) | Systemd timer running `hotspot-failover.sh` every minute. |
| `tools/system/snapshot_boot_good.sh` | STB (root) | Copies running `/boot/{zImage,uInitrd,dtb/...}` to `.good` fallback slots and records `/boot/.expected_kernel` before/after kernel updates. |

---

## 4. Diagnostics (`tools/diagnostics/`)

### 4A. Remote SSH Audits (`tools/diagnostics/ssh/`)

| Script | Usage | Purpose |
|---|---|---|
| `ssh_check.sh` | `bash tools/diagnostics/ssh/ssh_check.sh [stb]` | Full health summary: uptime, thermal, memory/zram/swap, eMMC & SD mounts, network interfaces, failed systemd units. |
| `check_bluetooth.sh` | `bash tools/diagnostics/ssh/check_bluetooth.sh [stb]` | Audits `rfkill`, `bluetooth.service`, loaded modules, `dmesg` BT/Wi-Fi entries, and firmware files. |
| `check_optimizations.sh` | `bash tools/diagnostics/ssh/check_optimizations.sh [stb]` | Verifies active sysctls, CPU governor, I/O schedulers, zram, and journal size. |
| `install_essentials.sh` | `bash tools/diagnostics/ssh/install_essentials.sh [stb]` | Updates APT packages and installs baseline CLI server utilities on the STB. |
| `reboot_and_check.sh` | `bash tools/diagnostics/ssh/reboot_and_check.sh [stb]` | Triggers remote reboot and polls SSH until the STB returns online cleanly. |

### 4B. Serial UART & U-Boot Helpers (`tools/diagnostics/serial/`)

All serial scripts accept `--port <COM-PORT>` (or `argv[1]`) and/or `STB_COM_PORT` environment variable.

| Script | Purpose |
|---|---|
| `boot_monitor.py` | Event-driven UART boot monitor: detects reboots, timestamps every line, saves per-boot logs, and outputs an automatic verdict (`OK login`, `STOPPED at U-Boot prompt`, `STUCK`). |
| `serial_monitor.py` | Lightweight raw UART tee/monitor with automatic CH340 port detection. |
| `serial_recovery.py` | Automated UART recovery helper restoring `/boot/emmc_autoscript.bak` (reads credentials from `STB_PASSWORD` env var). |
| `auto_restore_linux.py` | Catches U-Boot prompt over UART, boots Armbian cleanly, and restores backup boot script. |
| `uboot_interactive.py` | Interrupts autoboot and drops into an interactive serial U-Boot shell. |
| `test_bootm.py` | Tests `bootm` boot flows from USB over UART (`--image`, `--bootargs`). |
| `test_chainload_uboot.py` | Tests RAM chainloading of external `u-boot.ext` over UART without touching eMMC. |

### 4C. Binary DTB & Kernel Inspection (`tools/diagnostics/inspect/`)

| Script | Purpose |
|---|---|
| `read_dtb.py` | Pure-Python Flattened Device Tree (FDT) reader/dumper (no `dtc` required). |
| `diff_dtb.py` | Compares Wi-Fi/SDIO/MMC/pwrseq nodes between two `.dtb` files. |
| `find_gpio_offset.py` | Locates exact file offset of `/sdio-pwrseq` `reset-gpios` inside a `.dtb`. |
| `read_header.py` | Parses ARM64 Linux kernel header fields (`magic`, `text_offset`, `image_size`, `flags`) inside `.img.gz` or raw `Image`. |

---

## 5. Boot Scripts & Third-Party Utilities (`boot/`, `tools/vendor/`)

- `boot/emmc_autoscript.cmd` — Deterministic literal eMMC boot script with `.good` fallback slot (compile on STB via `mkimage`).
- `boot/aml_autoscript` & `boot/aml_autoscript.cmd` — MicroSD bypass boot script.
- `boot/boot_android_booti.cmd` — U-Boot `booti` script for native Android TV USB testing.
- `tools/vendor/ampack.exe` — Third-party Windows Amlogic firmware pack/unpack utility (binary only).
