> Terjemahan Bahasa Indonesia dari [docs/TOOLS_REFERENCE.md](../TOOLS_REFERENCE.md).

# Referensi Tools

Katalog lengkap seluruh script otomasi, unit systemd, dan utilitas diagnostik di repositori ini.

**Konvensi:**
- **Pemeliharaan Host PC -> STB:** Bash + OpenSSH bawaan (`ssh stb`).
- **Serial UART / raw disk Windows / parsing biner FDT & header:** Script Python 3 standalone.

---

## 1. Unduh Image & Flashing (`tools/flash/`)

| Script | Dijalankan Di | Fungsi & Penggunaan |
|---|---|---|
| `tools/flash/download_image.sh` | Host (Bash/Git Bash) | Mencari & mengunduh image Armbian Ophub `.img.gz` terbaru untuk B860H, verifikasi `.sha256` bila ada, dan ekstrak `.img`. Mendukung `--release trixie\|bookworm`, `--kernel 6.12\|6.18`, `--board`, `--dest`, `--url`. |
| `tools/flash/flash_sd.py` | Windows Host (Admin) | Menulis `.img` mentah langsung ke MicroSD `\\.\PhysicalDriveN` (`python tools/flash/flash_sd.py [drive] [volume] [image]`). |
| `tools/flash/partition_usb_android.py` | Windows Host (Admin) | Mempartisi flashdisk USB 8 GB+ untuk uji Android TV (256 MB FAT32 `BOOT` + rootfs ext4) dan menihilkan bootstrap x86 sektor 0 agar BootROM Amlogic tidak crash. |
| `tools/flash/flash_android_p2.py` | Windows Host (Admin) | Menulis `system.img` ext4 mentah ke partisi 2 flashdisk USB yang sudah dipartisi. |
| `tools/flash/simg2img.py` | Host (Python 3) | Konverter Android sparse image (`*.sparse.img`) ke ext4 mentah berbasis Python murni tanpa dependensi (`python tools/flash/simg2img.py <in.sparse> <out.raw>`). |

---

## 2. Patch Wi-Fi, DTB, U-Boot & Kernel (`tools/patch/`)

| Script | Dijalankan Di | Fungsi & Penggunaan |
|---|---|---|
| `tools/patch/ship_patch.sh` | Host -> STB (SSH) | Deployer Wi-Fi/DTB cerdas: memasang paket offline (`<2 dtk`) bila kernel STB cocok `6.12.114-ophub`, atau otomatis menjalankan `auto_patch_wifi_bt.sh` untuk Debian 13 Trixie / kernel baru (`--auto\|--offline\|--compile`, `--skip-dtb`, `--keep-bt`). |
| `tools/patch/auto_patch_wifi_bt.sh` | STB (root) | Compiler driver RTL8189FS (`8189fs.ko`) & patcher DTB BT hantu di perangkat. Mendukung Debian 12/13, Linux 6.12–6.18+, Ophub & Armbian Official. Override env: `HEADERS_TARBALL`, `DRIVER_REPO`, `DRIVER_DIR`. |
| `tools/patch/patch_dtb.py` | Host (Python 3) | Patcher biner FDT agnostik-phandle untuk `meson-gxl-s905x-p212.dtb` (alur eMMC mati): mengubah pin `reset-gpios` `/sdio-pwrseq` dari `85` -> `76` (mendukung `--dry-run`). |
| `tools/patch/patch_image_header.py` | Host (Python 3) | Mengubah `text_offset` header kernel ARM64 `Image` (offset byte 8) ke `0x1080000` agar U-Boot vendor tidak mengalami crash relokasi TrustZone (`ESR 0x96000210`). |
| `tools/patch/patch_uboot.py` | Host (Python 3) | Mengekstrak `.img.xz` Armbian dan menyuntikkan `firmware/uboot_HG680P-sdboot.bin` ke byte `0..441` dan `512..EOF` sambil mempertahankan tabel partisi MBR. |
| `tools/patch/do_dd.sh` | Linux / Git Bash | Versi `dd` dari `patch_uboot.py` untuk `Armbian_patched.img` yang sudah diekstrak. |
| `tools/patch/mkimage_script.py` | Host (Python 3) | Packer skrip U-Boot legacy berbasis Python murni (setara `mkimage -T script`). *(Untuk script eMMC live, tetap utamakan compile di STB memakai `mkimage` asli.)* |
| `tools/patch/set_uboot_autoboot.py` | Host (UART) | Terhubung ke prompt U-Boot lewat serial (`--port <COM-PORT>`) dan menyimpan `bootcmd` deterministik ke NVRAM eMMC lewat `saveenv`. |

---

## 3. Layanan Sistem & Optimasi STB (`tools/system/`)

| Berkas | Dijalankan Di | Fungsi & Penggunaan |
|---|---|---|
| `tools/system/apply_optimizations.sh` | Host -> STB (SSH) | Menerapkan tuning server headless via SSH (BBR + fq, `schedutil`, I/O scheduler, batas journal, kebijakan swap/zram, mask Bluetooth). |
| `tools/system/hdmi-console.sh` | STB (`/usr/local/bin/`) | Mematikan framebuffer & menghentikan `getty@tty1` saat EDID HDMI kosong; menyalakan kembali konsol login saat monitor/TV tersambung. |
| `tools/system/99-hdmi-console.rules` | STB (`/etc/udev/rules.d/`) | Aturan udev DRM hotplug yang memicu `/usr/local/bin/hdmi-console.sh`. |
| `tools/system/hotspot-failover.sh` | STB (`/usr/local/bin/`) | Watchdog AP darurat: menyalakan `B860H-AP` (`192.168.50.1/24` di `wlan1`) setelah 2x gagal ping uplink dan mematikannya kembali saat LAN pulih. |
| `tools/system/hotspot-failover.service` / `.timer` | STB (`/etc/systemd/system/`) | Timer systemd yang menjalankan `hotspot-failover.sh` tiap 1 menit. |
| `tools/system/snapshot_boot_good.sh` | STB (root) | Menyalin `/boot/{zImage,uInitrd,dtb/...}` yang sedang aktif ke slot cadangan `.good` dan mencatat `/boot/.expected_kernel` sebelum/sesudah update kernel. |

---

## 4. Diagnostik (`tools/diagnostics/`)

### 4A. Audit Jarak Jauh via SSH (`tools/diagnostics/ssh/`)

| Script | Penggunaan | Fungsi |
|---|---|---|
| `ssh_check.sh` | `bash tools/diagnostics/ssh/ssh_check.sh [stb]` | Ringkasan kesehatan sistem: uptime, suhu, RAM/zram/swap, mount eMMC & SD, antarmuka jaringan, unit systemd gagal. |
| `check_bluetooth.sh` | `bash tools/diagnostics/ssh/check_bluetooth.sh [stb]` | Audit `rfkill`, `bluetooth.service`, modul aktif, log `dmesg` BT/Wi-Fi, dan berkas firmware. |
| `check_optimizations.sh` | `bash tools/diagnostics/ssh/check_optimizations.sh [stb]` | Memverifikasi sysctl, CPU governor, I/O scheduler, zram, dan ukuran journal aktif. |
| `install_essentials.sh` | `bash tools/diagnostics/ssh/install_essentials.sh [stb]` | Memperbarui paket APT dan memasang utilitas CLI server dasar di STB. |
| `reboot_and_check.sh` | `bash tools/diagnostics/ssh/reboot_and_check.sh [stb]` | Memicu reboot jarak jauh dan memantau SSH hingga STB kembali online. |

### 4B. Serial UART & Pemulihan U-Boot (`tools/diagnostics/serial/`)

Seluruh script serial menerima `--port <COM-PORT>` (atau `argv[1]`) dan/atau variabel environment `STB_COM_PORT`.

| Script | Fungsi |
|---|---|
| `boot_monitor.py` | Monitor boot UART berbasis event: mendeteksi reboot, memberi timestamp per baris, menyimpan log per sesi boot, dan memberi vonis otomatis (`OK login`, `STOPPED at U-Boot prompt`, `STUCK`). |
| `serial_monitor.py` | Monitor/tee UART ringan dengan deteksi otomatis adapter CH340. |
| `serial_recovery.py` | Pemulihan UART otomatis yang mengembalikan `/boot/emmc_autoscript.bak` (membaca kredensial dari env `STB_PASSWORD`). |
| `auto_restore_linux.py` | Menangkap prompt U-Boot via UART, boot Armbian bersih, dan memulihkan script boot cadangan. |
| `uboot_interactive.py` | Menginterupsi autoboot dan membuka shell U-Boot interaktif lewat serial. |
| `test_bootm.py` | Menguji alur `bootm` dari USB lewat UART (`--image`, `--bootargs`). |
| `test_chainload_uboot.py` | Menguji RAM chainload `u-boot.ext` eksternal lewat UART tanpa menyentuh eMMC. |

### 4C. Inspeksi Biner DTB & Kernel (`tools/diagnostics/inspect/`)

| Script | Fungsi |
|---|---|
| `read_dtb.py` | Pembaca/dumper Flattened Device Tree (FDT) berbasis Python murni (tanpa perlu `dtc`). |
| `diff_dtb.py` | Membandingkan node Wi-Fi/SDIO/MMC/pwrseq di antara dua berkas `.dtb`. |
| `find_gpio_offset.py` | Mencari offset byte persis dari `/sdio-pwrseq` `reset-gpios` di dalam berkas `.dtb`. |
| `read_header.py` | Membaca field header kernel ARM64 (`magic`, `text_offset`, `image_size`, `flags`) pada `.img.gz` atau `Image` mentah. |

---

## 5. Skrip Boot & Utilitas Pihak Ketiga (`boot/`, `tools/vendor/`)

- `boot/emmc_autoscript.cmd` — Skrip boot eMMC literal deterministik dengan slot cadangan `.good` (compile di STB via `mkimage`).
- `boot/aml_autoscript` & `boot/aml_autoscript.cmd` — Skrip boot bypass MicroSD.
- `boot/boot_android_booti.cmd` — Skrip U-Boot `booti` untuk pengujian Android TV native dari USB.
- `tools/vendor/ampack.exe` — Utilitas pack/unpack firmware Amlogic pihak ketiga untuk Windows (biner saja).
