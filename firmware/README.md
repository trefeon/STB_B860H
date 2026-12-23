# Firmware & Bootloader Inventory

Reference bootloaders, unpatched stock DTB, and legacy Amlogic unbrick artifacts for **ZTE ZXV10 B860H V1/V2 (Amlogic S905X)**.

| File | Description | Used By |
|---|---|---|
| `uboot_HG680P-sdboot.bin` | Signed Amlogic GXL U-Boot binary capable of MicroSD raw-sector boot (verified 26-byte MBR diff vs live B860H eMMC bootloader) | `tools/patch/patch_uboot.py`, `tools/patch/do_dd.sh` |
| `uboot_B860H-emmc-stock.bin` | Stock B860H eMMC U-Boot reference dump | Reference / forensics |
| `meson-gxl-s905x-p212-stock-unpatched.dtb` | Reference mainline p212 DTB (`reset-gpios` cell at `/sdio-pwrseq`) | Reference / testing `tools/patch/patch_dtb.py` |
| `legacy/` | Legacy Amlogic `BootcardMaker.exe`, multiboot autoscripts, `bootloader_legacy.bin`, `factory_update_param.aml`, and `usb-unlock/bootloader.img` | Legacy USB/SD recovery reference |

> **Warning (eFuse Secure Boot):** Retail B860H units enforce `[EFUSE_MSG] keynum is 4`. Never flash unsigned bootloaders directly to internal eMMC sectors `0..4MB`. Use the MicroSD raw-sector bypass ([PERMANENT_SD_BOOT_GUIDE.md](../docs/PERMANENT_SD_BOOT_GUIDE.md)) or RAM chainloading instead.
