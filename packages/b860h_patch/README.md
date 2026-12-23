# B860H Offline Wi-Fi & DTB Patch Bundle

Prebuilt offline bundle for instant (<2 s, zero internet) patching of **ZTE ZXV10 B860H** on Ophub Armbian.

## Exact Target Metadata

| File | Purpose | Target / Details |
|---|---|---|
| `8189fs.ko` | Out-of-tree Realtek RTL8189FS SDIO Wi-Fi module | `vermagic=6.12.114-ophub SMP preempt mod_unload aarch64` |
| `meson-gxl-s905x-b860h.dtb` | Patched Device Tree (phantom `brcm,bcm43438-bt` disabled) | Built from Ophub `6.12.114-ophub` DTB |
| `install.sh` | Offline installer with pre-flight vermagic verification | Writes `/etc/modules-load.d/8189fs.conf` and masks BT |

## When to Use This Bundle vs On-Device Compiler

- **Running `6.12.114-ophub`:** Run `bash tools/patch/ship_patch.sh stb` from your PC (or `bash install.sh` on the STB) — installs in <2 seconds offline.
- **Running Debian 13 (Trixie), `6.12.122-ophub`, `6.18.y-ophub`, or Official Armbian:** The prebuilt `8189fs.ko` will **not** load on a different kernel version. `install.sh` detects the mismatch and stops safely. Use the smart deployer or on-device compiler instead:
  ```bash
  # From PC (auto-detects kernel mismatch and switches to on-device build):
  bash tools/patch/ship_patch.sh stb

  # Directly on STB:
  sudo bash tools/patch/auto_patch_wifi_bt.sh
  ```

See [docs/WIFI_PATCH_GUIDE.md](../../docs/WIFI_PATCH_GUIDE.md) for full details.
