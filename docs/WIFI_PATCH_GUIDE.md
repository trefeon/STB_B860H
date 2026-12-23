# Wi-Fi (RTL8189FS) & Phantom Bluetooth DTB Patch Guide

> **Bahasa Indonesia:** [docs/id/WIFI_PATCH_GUIDE.md](id/WIFI_PATCH_GUIDE.md)

The **ZTE ZXV10 B860H V1/V2** uses an onboard **Realtek RTL8189FS / RTL8189FTV** SDIO Wi-Fi chipset (`SDIO_ID=024C:F179`) and has **no onboard Bluetooth hardware**. Stock Armbian/Ophub images exhibit two out-of-the-box issues:

1. **Missing Wi-Fi driver:** `8189fs` is out-of-tree and absent in stock Ophub Linux 6.x kernels.
2. **15-second boot hang / dmesg spam:** The stock DTB (`meson-gxl-s905x-b860h.dtb`) declares a phantom `brcm,bcm43438-bt` UART node that stalls Bluetooth initialization at boot.

---

## Debian & Kernel Compatibility Matrix

Kernel version (not Debian codename alone) dictates whether a prebuilt `.ko` loads or an on-device compile is required:

| OS Release | Kernel | Recommended Command | How It Works |
|---|---|---|---|
| **Debian 13 (Trixie)** — Ophub | `6.12.y-ophub` (LTS) | `bash tools/patch/ship_patch.sh stb` | Auto-compiles `8189fs.ko` on STB, strips `-ophub` for headers, writes `/etc/modules-load.d/8189fs.conf`, patches active DTB |
| **Debian 13 (Trixie)** — Ophub | `6.18.y-ophub` (Current) | `bash tools/patch/ship_patch.sh stb` | Same as above; uses Linux 6.15/6.16 timer APIs (`timer_delete_sync`, `timer_container_of`), strips removed `EXTRA_CFLAGS`, and sets GCC 14 compat flags |
| **Debian 12 (Bookworm)** — Ophub | `6.12.114-ophub` | `bash tools/patch/ship_patch.sh stb` | Exact vermagic match -> installs prebuilt offline bundle in <2 s (zero internet) |
| **Debian 12 (Bookworm)** — Ophub | Other `6.12.y-ophub` | `bash tools/patch/ship_patch.sh stb` | Auto-compiles on STB; patches GCC 12/13 `-fmin-function-alignment=` and recompiles `modpost` if needed |
| **Official Armbian** (`aml-s9xx-box`) | `6.12+` / `6.18+` | `sudo bash tools/patch/auto_patch_wifi_bt.sh` | Installs `linux-headers-*` via APT, reads `/boot/armbianEnv.txt` (`fdtfile=`), builds & loads `8189fs` |
| **Dead eMMC** (generic `p212` DTB) | Any `6.x` / `7.x` | `python tools/patch/patch_dtb.py <path/to/p212.dtb>` | Phandle-agnostic binary patch redirecting `/sdio-pwrseq` `reset-gpios` pin `85` -> `76` |

*(Note: Official Armbian upstream re-enabled an in-framework `rtl8189fs` fork in `armbian/build#10092` for newer `meson64` builds; check `modprobe 8189fs` first on official Armbian before building.)*

---

## Method 1: Smart One-Command Deploy from Your PC (Recommended)

Run from the repository root on your PC/laptop (requires SSH access to your STB):

```bash
# Auto mode (default): offline bundle if target is 6.12.114-ophub, otherwise on-device compile
bash tools/patch/ship_patch.sh stb

# Force on-device compile (e.g. Debian 13 Trixie, 6.12.122+, 6.18.x)
bash tools/patch/ship_patch.sh stb --compile

# Force offline prebuilt bundle (6.12.114-ophub only)
bash tools/patch/ship_patch.sh stb --offline

# Keep Bluetooth services enabled (if you use an external USB BT dongle)
bash tools/patch/ship_patch.sh stb --keep-bt
```

---

## Method 2: Direct On-Device Build (Debian 12 Bookworm & Debian 13 Trixie)

Copy [tools/patch/auto_patch_wifi_bt.sh](../tools/patch/auto_patch_wifi_bt.sh) to the STB and run as root:

```bash
sudo bash auto_patch_wifi_bt.sh
```

### What `auto_patch_wifi_bt.sh` Does Under the Hood

1. **Dependencies:** Installs `build-essential`, `git`, `curl`, `wget`, `device-tree-compiler`, `bc`, `kmod`, `libssl-dev`.
2. **Kernel headers:**
   - On `*-ophub` kernels: strips `-ophub` (`6.12.122-ophub` -> `6.12.122`) and fetches `deb-<base>.tar.gz` across Ophub release channels (`kernel_stable`, `kernel_beta`, `kernel_flippy`). Supports offline override via `HEADERS_TARBALL=/path/to/deb-X.Y.Z.tar.gz`.
   - On Official Armbian / Debian kernels: installs `linux-headers-$(uname -r)` (or `linux-headers-{current,edge,vendor}-meson64`) via `apt-get`.
3. **Toolchain compatibility:**
   - GCC `< 14` (Bookworm): rewrites `-fmin-function-alignment=` -> `-falign-functions=` in Kbuild Makefile.
   - GCC `14+` (Trixie): keeps `-fmin-function-alignment=` intact and passes `-Wno-error=incompatible-pointer-types -Wno-error=implicit-function-declaration -Wno-error=int-conversion -Wno-error=missing-prototypes` via `USER_EXTRA_CFLAGS`.
   - Recompiles `scripts/mod/modpost` natively only if the shipped binary fails to execute on host glibc.
4. **Driver compatibility (`gustiarto/rtl8189fs-armbian`):**
   - Inspects `${KSRC}/include/net/cfg80211.h` directly to detect Linux 6.12.y LTS backports of `set_monitor_channel` taking `struct net_device *`.
   - Strips obsolete `EXTRA_CFLAGS` / `EXTRA_LDFLAGS` tail lines removed in Linux 6.15+ Kbuild.
5. **Module persistence:** Installs `8189fs.ko`, runs `depmod -a`, writes `/etc/modules-load.d/8189fs.conf` (the systemd standard on both Debian 12 and Debian 13 Trixie where `/etc/modules` is obsolete), and loads `8189fs`.
6. **Scoped DTB cleanup:** Reads active DTB from `/boot/uEnv.txt` (`FDT=`) or `/boot/armbianEnv.txt` (`fdtfile=`), decompiles via `dtc`, and disables **only** the `bluetooth { ... }` block matching `compatible = "brcm,bcm43438-bt";` (idempotent; preserves backup `.orig.bak` and `.bak`).

### Optional Flags & Overrides

```bash
# Skip DTB patching (driver only)
sudo bash auto_patch_wifi_bt.sh --skip-dtb

# Do not mask bluetooth.service or blacklist hci_uart/btbcm (for USB BT dongles)
sudo bash auto_patch_wifi_bt.sh --keep-bt

# Use a locally downloaded Ophub headers archive
sudo HEADERS_TARBALL=/root/deb-6.12.122.tar.gz bash auto_patch_wifi_bt.sh
```

---

## Method 3: Offline Prebuilt Bundle (`6.12.114-ophub` Only)

Files live in [packages/b860h_patch/](../packages/b860h_patch/README.md). Running `bash packages/b860h_patch/install.sh` checks the `.ko` vermagic against `uname -r` before installing and aborts safely on mismatch so you never break a newer kernel.

---

## Method 4: Dead-eMMC Generic `p212` DTB GPIO Patch

When booting mainline/generic `meson-gxl-s905x-p212.dtb` on a dead-eMMC B860H, the SDIO Wi-Fi reset pin is wired to GPIO **76** (`0x4c`) instead of p212's pin **85** (`0x55`). Patch the DTB on your PC before inserting the SD card:

```bash
# Inspect without modifying
python tools/patch/patch_dtb.py <BOOT>/dtb/amlogic/meson-gxl-s905x-p212.dtb --dry-run

# Patch in place (creates .bak backup, preserves the DTB's own GPIO phandle)
python tools/patch/patch_dtb.py <BOOT>/dtb/amlogic/meson-gxl-s905x-p212.dtb
```

---

## Verification & Post-Kernel-Update SOP

### Empirical Build & DTB Verification (Debian 13 Trixie ARM64)

Tested directly on ARM64 **Debian GNU/Linux 13 (trixie)** (`gcc (Debian 14.2.0-19) 14.2.0`) against upstream Ophub `kernel_stable` packages (`deb-6.12.122.tar.gz` and `deb-6.18.68.tar.gz`):

| Kernel Target | `8189fs.ko` Build | Verified `modinfo` Metadata | Stock `meson-gxl-s905x-b860h.dtb` Patch |
|---|---|---|---|
| **`6.12.122-ophub` (LTS)** | Pass (`3.0 MB`) | `vermagic: 6.12.122-ophub SMP preempt mod_unload aarch64` · `alias: sdio:c*v024CdF179*` · `depends: cfg80211` | Confirmed phantom `brcm,bcm43438-bt` node adjacent to `serial@84dc` (`status = "disabled"`), handled cleanly by scoped `awk` patcher |
| **`6.18.68-ophub` (Current)** | Pass (`3.0 MB`) | `vermagic: 6.18.68-ophub SMP preempt mod_unload aarch64` · `alias: sdio:c*v024CdF179*` · `depends: cfg80211` | Scoped `awk` added `+ status = "disabled";` inside `bluetooth` node only; `dtc` round-trip recompile succeeded (`40901 bytes`) |

*(Note: Build, ABI `vermagic`/`cfg80211`/`sdio` metadata, and DTB patching are empirically verified on Debian 13 Trixie ARM64; live on-hardware RF boot verification has been completed on Debian 12 Bookworm `6.12.114-ophub` and remains pending on a booted Trixie image.)*

Verify Wi-Fi and Bluetooth state after patching (and rebooting if the DTB changed):

```bash
ip -br addr show wlan0
nmcli dev wifi list
bash tools/diagnostics/ssh/check_bluetooth.sh stb
```

> **Important after `armbian-update`:** Kernel updates replace `/boot/dtb/amlogic/meson-gxl-s905x-b860h.dtb` and install a new `/lib/modules/<new-ver>/` tree without `8189fs.ko`. Always run `bash tools/patch/ship_patch.sh stb` after updating the kernel, then refresh the `.good` fallback slot with `sudo bash tools/system/snapshot_boot_good.sh`. See [SELF_HEALING_BOOT.md](SELF_HEALING_BOOT.md).

## Troubleshooting

- **`Could not download deb-X.Y.Z.tar.gz`:** Ophub keeps only recent point releases in `kernel_stable`. Run `sudo armbian-update` to move to an active point release (e.g. latest `6.12.y` or `6.18.y`), then re-run `auto_patch_wifi_bt.sh`.
- **`wlan0` not appearing immediately after fresh install:** Reboot once so the newly patched DTB takes effect, then check `dmesg | grep -iE '8189|mmc|sdio'`.
- **Wi-Fi scan hangs on first boot:** Run `sudo armbian-config` -> **Network** -> revert network config to Armbian defaults, then reboot.
