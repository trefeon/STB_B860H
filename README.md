# ZTE ZXV10 B860H — Armbian Linux Toolkit & Engineering Guide

> **Canonical Language:** English · **Bahasa Indonesia:** [docs/id/README.id.md](docs/id/README.id.md) · [Indeks Indonesia](docs/id/INDEX.id.md)

Complete installation guides, low-level BootROM/eMMC research, out-of-tree **Realtek RTL8189FS Wi-Fi** patching, self-healing boot automation, and UART diagnostic tools for running modern **Armbian Linux (Debian 12 Bookworm & Debian 13 Trixie)** on the **ZTE ZXV10 B860H V1/V2** (Amlogic S905X, 2 GB RAM, 8 GB eMMC).

---

## Compatibility Matrix

| Target OS | Kernel | Boot Target | Onboard Wi-Fi (`8189fs`) & Phantom BT Fix | Status |
|---|---|---|---|---|
| **Debian 13 (Trixie)** — Ophub Armbian | `6.12.y-ophub` (LTS) | Healthy eMMC / SD | `bash tools/patch/ship_patch.sh stb` (auto on-device compile) | Build & DTB Verified (`6.12.122-ophub`, GCC 14.2) |
| **Debian 13 (Trixie)** — Ophub Armbian | `6.18.y-ophub` (Current) | Healthy eMMC / SD | `bash tools/patch/ship_patch.sh stb` (auto on-device compile) | Build & DTB Verified (`6.18.68-ophub`, GCC 14.2) |
| **Debian 12 (Bookworm)** — Ophub Armbian | `6.12.114-ophub` | Healthy eMMC | `bash tools/patch/ship_patch.sh stb` (instant <2s offline bundle) | Live Hardware Verified |
| **Debian 12 (Bookworm)** — Ophub Armbian | Other `6.12.y-ophub` | Healthy eMMC | `bash tools/patch/ship_patch.sh stb` (auto on-device compile) | Live Hardware Verified |
| **Official Armbian** (`aml-s9xx-box`) | `6.12+` / `6.18+` | Dead eMMC (SD Bypass) | `tools/patch/patch_dtb.py` + `tools/patch/auto_patch_wifi_bt.sh` | Supported |

---

## Choose Your Path

| Your Situation | Start Here |
|---|---|
| **Healthy eMMC** (fresh box or ex-PPPwn / Android TV) — want a reliable headless home server | [Full Setup Guide](docs/STB_B860H_FULL_SETUP_GUIDE.md) · [Modern Armbian 6.x Install Guide](docs/MODERN_ARMBIAN_6X_INSTALL_GUIDE.md) |
| **Wi-Fi (`wlan0`) missing or 15s Bluetooth boot hang** on Debian 12/13 (6.12 or 6.18) | [Wi-Fi & DTB Patch Guide](docs/WIFI_PATCH_GUIDE.md) |
| **Dead / corrupted eMMC** — boot Armbian permanently from MicroSD | [Permanent SD Boot Guide](docs/PERMANENT_SD_BOOT_GUIDE.md) · [Research & Recovery Guide](docs/RESEARCH_AND_RECOVERY_GUIDE.md) |
| **Safe kernel updates & deterministic cold boot** (fix `gxl_p212_v1#` prompt) | [Self-Healing Boot SOP](docs/SELF_HEALING_BOOT.md) |
| **Explore every script in `tools/`** (flash, patch, systemd, SSH, UART) | [Tools Reference](docs/TOOLS_REFERENCE.md) |

---

## Quick Start: Healthy eMMC (Debian 13 Trixie / Debian 12 Bookworm)

### 1. Download & Flash Armbian

```bash
# Latest Debian 13 (Trixie) with Kernel 6.12 LTS (default)
bash tools/flash/download_image.sh

# Or pick Kernel 6.18 / Debian 12 Bookworm explicitly
bash tools/flash/download_image.sh --release trixie --kernel 6.18
bash tools/flash/download_image.sh --release bookworm --kernel 6.12
```

Flash the extracted `.img` to a MicroSD card with BalenaEtcher, Rufus, or (Windows Administrator):

```bash
python tools/flash/flash_sd.py
```

### 2. Migrate to Internal eMMC

1. Verify `/boot/uEnv.txt` on the SD card `BOOT` partition points to `FDT=/dtb/amlogic/meson-gxl-s905x-b860h.dtb` with `rootdelay=10`.
2. Insert the MicroSD, power on, SSH in (`root` / `1234`), and migrate to eMMC:
   ```bash
   sudo armbian-install   # Model ID: 106 (B860H), Filesystem: 1 (ext4)
   ```
3. Run `sudo poweroff`, remove the installer MicroSD, and power on to boot from eMMC.
4. *(Optional)* Repurpose a dedicated A1 MicroSD card as pure ext4 internal storage (`/mnt/storage`, swapfile, Docker root) — see [Full Setup Guide §4](docs/STB_B860H_FULL_SETUP_GUIDE.md#4-repurpose-microsd-as-internal-storage).

### 3. Patch Onboard Wi-Fi (RTL8189FS) & Phantom Bluetooth DTB

From your PC (auto-selects instant offline install for `6.12.114-ophub` or on-device build for Debian 13 Trixie / newer kernels):

```bash
bash tools/patch/ship_patch.sh stb
```

Or run directly on the STB:

```bash
sudo bash tools/patch/auto_patch_wifi_bt.sh
```

See [Wi-Fi & DTB Patch Guide](docs/WIFI_PATCH_GUIDE.md) for Debian 13 Trixie, Kernel 6.18, and post-update instructions.

### 4. Deterministic Cold Boot & Server Hardening

- Install deterministic `/boot/emmc_autoscript` (from [boot/emmc_autoscript.cmd](boot/emmc_autoscript.cmd)) and persist NVRAM `bootcmd` to eliminate vendor U-Boot `gxl_p212_v1#` cold-boot stalls — see [Full Setup Guide §6](docs/STB_B860H_FULL_SETUP_GUIDE.md#6-deterministic-boot-fix-for-the-gxl_p212_v1-prompt) and [Self-Healing Boot](docs/SELF_HEALING_BOOT.md).
- Apply server optimizations and audit health over SSH:
  ```bash
  bash tools/system/apply_optimizations.sh stb
  bash tools/diagnostics/ssh/ssh_check.sh stb
  ```

---

## Quick Start: Dead eMMC Bypass (MicroSD-Only Boot)

For B860H boards with dead internal eMMC, bypass eMMC in 4 steps:

```text
[1. Flash Armbian .img.xz] -> [2. Inject SD U-Boot] -> [3. Patch Kernel text_offset] -> [4. Patch p212 DTB Wi-Fi GPIO]
```

```bash
python tools/patch/patch_uboot.py                                     # Inject HG680P SD U-Boot (preserves MBR)
python tools/patch/patch_image_header.py <BOOT>/Image                 # Patch text_offset -> 0x1080000 (prevent ESR 0x96000210)
python tools/patch/patch_dtb.py <BOOT>/dtb/amlogic/meson-gxl-s905x-p212.dtb  # Redirect Wi-Fi reset GPIO 85 -> 76
```

Full walkthrough, `uEnv.txt` template, and BootROM internals: [Permanent SD Boot Guide](docs/PERMANENT_SD_BOOT_GUIDE.md) · [eMMC Bypass Research](docs/EMMC_BYPASS_RESEARCH.md).

---

## Hardware UART Pinout & Boot Diagnostics

Connect a 3.3 V USB-TTL adapter (CH340/CP2102) to PCB header `X2` (**do not connect VCC**):

| USB-TTL | B860H Header `X2` | Serial Settings |
|---|---|---|
| `GND` | `GND` | `115200 8N1` |
| `TX` | `RXD` | No flow control |
| `RX` | `TXD` | 3.3 V TTL |

![B860H UART Header X2 Pinout](docs/assets/b860h_uart_pinout.png)

Monitor boots with automatic hang/login verdicts:

```bash
python tools/diagnostics/serial/boot_monitor.py --port <COM-PORT>
```

---

## Repository Structure

```text
STB_B860H/
├── README.md                          # Project overview (English canonical)
├── LICENSE                            # MIT License
├── boot/                              # Active U-Boot boot scripts (emmc, sd, android USB)
├── firmware/                          # Stock/SD U-Boot binaries, reference DTB, legacy unbrick set
│   └── README.md
├── packages/
│   └── b860h_patch/                   # Prebuilt offline Wi-Fi (8189fs.ko) + DTB bundle (6.12.114-ophub)
├── tools/
│   ├── flash/                         # Image downloader, Windows raw SD/USB flashers, simg2img
│   ├── patch/                         # Wi-Fi/BT auto-patcher, smart SSH deployer, DTB/header/U-Boot patchers
│   ├── system/                        # Server tuning, HDMI console policy, emergency AP failover, boot snapshot
│   ├── diagnostics/
│   │   ├── ssh/                       # Remote SSH health, BT/RF, and optimization audits
│   │   ├── serial/                    # UART boot monitor, U-Boot interactive/recovery helpers
│   │   └── inspect/                   # Offline FDT/DTB and ARM64 kernel header parsers
│   └── vendor/                        # Third-party Amlogic pack/unpack utility (ampack.exe)
└── docs/                              # Full English documentation + Indonesian mirror (docs/id/)
    ├── INDEX.md                       # Complete English documentation index
    ├── WIFI_PATCH_GUIDE.md            # RTL8189FS Wi-Fi & BT DTB patching (Debian 12/13, 6.12/6.18)
    ├── TOOLS_REFERENCE.md             # Full catalog of all scripts and CLI flags
    ├── STB_B860H_FULL_SETUP_GUIDE.md  # Production server setup end-to-end
    ├── MODERN_ARMBIAN_6X_INSTALL_GUIDE.md
    ├── SELF_HEALING_BOOT.md           # Boot SPOF map & safe kernel update SOP
    ├── PERMANENT_SD_BOOT_GUIDE.md     # Dead-eMMC MicroSD bypass guide
    ├── RESEARCH_AND_RECOVERY_GUIDE.md # Low-level recovery runbook
    ├── EMMC_BYPASS_RESEARCH.md        # BootROM / ATF / kernel relocation study
    ├── SUMMARY_OF_WORK.md             # Chronological engineering log
    ├── ARMBIAN_BUILD_PREPARATION.md   # Building Armbian from source
    ├── assets/                        # Pinout & tutorial diagrams
    ├── references/                    # Reference Ophub autoscripts
    └── id/                            # 1:1 Bahasa Indonesia documentation mirror
```

---

## Documentation Index

Browse the complete catalog in [docs/INDEX.md](docs/INDEX.md) (English) or [docs/id/INDEX.id.md](docs/id/INDEX.id.md) (Bahasa Indonesia).

## Safety & License

- **eFuse notice:** B860H retail units ship with Amlogic secure boot (`[EFUSE_MSG] keynum is 4`). Never overwrite the internal eMMC bootloader region blindly; use RAM chainloading or the MicroSD bypass instead.
- **Raw disk warning:** Scripts in `tools/flash/` write raw sectors to physical disks. Always double-check target drive numbers before running.
- Released under the [MIT License](LICENSE). Third-party vendor/driver binaries retain their respective upstream licenses.
