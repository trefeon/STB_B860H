> Terjemahan Bahasa Indonesia dari [README.md](../../README.md).
> Indeks lengkap Bahasa Indonesia: [docs/id/INDEX.id.md](INDEX.id.md)

# ZTE ZXV10 B860H — Toolkit Armbian Linux & Panduan Rekayasa

Panduan instalasi lengkap, riset BootROM/eMMC tingkat rendah, patch Wi-Fi out-of-tree **Realtek RTL8189FS**, otomasi boot mandiri-pulih (*self-healing boot*), serta perkakas diagnostik UART untuk menjalankan **Armbian Linux modern (Debian 12 Bookworm & Debian 13 Trixie)** pada STB **ZTE ZXV10 B860H V1/V2** (Amlogic S905X, RAM 2 GB, eMMC 8 GB).

---

## Matriks Kompatibilitas

| OS Target | Kernel | Media Boot | Patch Wi-Fi (`8189fs`) & BT Hantu | Status |
|---|---|---|---|---|
| **Debian 13 (Trixie)** — Ophub Armbian | `6.12.y-ophub` (LTS) | eMMC Sehat / SD | `bash tools/patch/ship_patch.sh stb` (auto compile di perangkat) | Build & DTB Terverifikasi (`6.12.122-ophub`, GCC 14.2) |
| **Debian 13 (Trixie)** — Ophub Armbian | `6.18.y-ophub` (Current) | eMMC Sehat / SD | `bash tools/patch/ship_patch.sh stb` (auto compile di perangkat) | Build & DTB Terverifikasi (`6.18.68-ophub`, GCC 14.2) |
| **Debian 12 (Bookworm)** — Ophub Armbian | `6.12.114-ophub` | eMMC Sehat | `bash tools/patch/ship_patch.sh stb` (paket offline instan <2 dtk) | Terverifikasi Live Hardware |
| **Debian 12 (Bookworm)** — Ophub Armbian | `6.12.y-ophub` lain | eMMC Sehat | `bash tools/patch/ship_patch.sh stb` (auto compile di perangkat) | Terverifikasi Live Hardware |
| **Armbian Official** (`aml-s9xx-box`) | `6.12+` / `6.18+` | eMMC Mati (Bypass SD) | `tools/patch/patch_dtb.py` + `tools/patch/auto_patch_wifi_bt.sh` | Didukung |

---

## Pilih Jalur Panduan Anda

| Kondisi Perangkat | Mulai di Sini |
|---|---|
| **eMMC sehat** (unit baru atau eks-PPPwn / Android TV) — ingin home server headless stabil | [Panduan Setup Lengkap](STB_B860H_FULL_SETUP_GUIDE.md) · [Panduan Instalasi Armbian 6.x](MODERN_ARMBIAN_6X_INSTALL_GUIDE.md) |
| **Wi-Fi (`wlan0`) tidak muncul atau boot hang 15 detik karena BT hantu** di Debian 12/13 | [Panduan Patch Wi-Fi & DTB](WIFI_PATCH_GUIDE.md) |
| **eMMC mati / rusak** — boot Armbian permanen langsung dari MicroSD | [Panduan Boot SD Permanen](PERMANENT_SD_BOOT_GUIDE.md) · [Panduan Riset & Pemulihan](RESEARCH_AND_RECOVERY_GUIDE.md) |
| **Update kernel aman & cold boot deterministik** (atasi prompt `gxl_p212_v1#`) | [SOP Self-Healing Boot](SELF_HEALING_BOOT.md) |
| **Daftar seluruh script di `tools/`** (flash, patch, systemd, SSH, UART) | [Referensi Tools](TOOLS_REFERENCE.md) |

---

## Mulai Cepat: eMMC Sehat (Debian 13 Trixie / Debian 12 Bookworm)

### 1. Unduh & Flash Image Armbian

```bash
# Debian 13 (Trixie) terbaru dengan Kernel 6.12 LTS (default)
bash tools/flash/download_image.sh

# Atau pilih Kernel 6.18 / Debian 12 Bookworm secara eksplisit
bash tools/flash/download_image.sh --release trixie --kernel 6.18
bash tools/flash/download_image.sh --release bookworm --kernel 6.12
```

Flash berkas `.img` hasil ekstrak ke MicroSD menggunakan BalenaEtcher, Rufus, atau (Windows Administrator):

```bash
python tools/flash/flash_sd.py
```

### 2. Migrasi ke eMMC Internal

1. Pastikan `/boot/uEnv.txt` pada partisi `BOOT` MicroSD menunjuk ke `FDT=/dtb/amlogic/meson-gxl-s905x-b860h.dtb` dengan `rootdelay=10`.
2. Masukkan MicroSD, nyalakan STB, masuk lewat SSH (`root` / `1234`), lalu migrasi ke eMMC:
   ```bash
   sudo armbian-install   # Model ID: 106 (B860H), Filesystem: 1 (ext4)
   ```
3. Jalankan `sudo poweroff`, cabut MicroSD installer, lalu nyalakan ulang agar STB boot dari eMMC.
4. *(Opsional)* Alih fungsikan MicroSD A1 terpisah sebagai penyimpanan internal ext4 murni (`/mnt/storage`, swapfile, Docker root) — lihat [Panduan Setup Lengkap §4](STB_B860H_FULL_SETUP_GUIDE.md).

### 3. Patch Wi-Fi Internal (RTL8189FS) & DTB Bluetooth Hantu

Dari PC/laptop Anda (otomatis memilih paket offline <2 dtk untuk `6.12.114-ophub` atau compile di perangkat untuk Debian 13 Trixie / kernel lebih baru):

```bash
bash tools/patch/ship_patch.sh stb
```

Atau jalankan langsung di STB:

```bash
sudo bash tools/patch/auto_patch_wifi_bt.sh
```

Detail lengkap Debian 13 Trixie, Kernel 6.18, dan SOP pasca-update kernel tersedia di [Panduan Patch Wi-Fi & DTB](WIFI_PATCH_GUIDE.md).

### 4. Cold Boot Deterministik & Optimasi Server

- Pasang `/boot/emmc_autoscript` deterministik (dari [boot/emmc_autoscript.cmd](../../boot/emmc_autoscript.cmd)) dan simpan `bootcmd` di NVRAM agar cold boot tidak berhenti di prompt `gxl_p212_v1#` — lihat [Panduan Setup Lengkap §6](STB_B860H_FULL_SETUP_GUIDE.md) dan [Self-Healing Boot](SELF_HEALING_BOOT.md).
- Terapkan optimasi server dan cek kesehatan lewat SSH:
  ```bash
  bash tools/system/apply_optimizations.sh stb
  bash tools/diagnostics/ssh/ssh_check.sh stb
  ```

---

## Mulai Cepat: Bypass eMMC Mati (Boot MicroSD Saja)

Untuk unit B860H dengan eMMC internal rusak total, lakukan bypass dalam 4 tahap:

```text
[1. Flash Armbian .img.xz] -> [2. Injeksi U-Boot SD] -> [3. Patch text_offset Kernel] -> [4. Patch GPIO Wi-Fi DTB p212]
```

```bash
python tools/patch/patch_uboot.py                                     # Injeksi U-Boot SD HG680P (MBR terjaga)
python tools/patch/patch_image_header.py <BOOT>/Image                 # Patch text_offset -> 0x1080000 (cegah ESR 0x96000210)
python tools/patch/patch_dtb.py <BOOT>/dtb/amlogic/meson-gxl-s905x-p212.dtb  # Arahkan GPIO reset Wi-Fi 85 -> 76
```

Panduan lengkap, konfigurasi `uEnv.txt`, dan riset BootROM: [Panduan Boot SD Permanen](PERMANENT_SD_BOOT_GUIDE.md) · [Riset Bypass eMMC](EMMC_BYPASS_RESEARCH.md).

---

## Pinout UART & Diagnostik Boot

Hubungkan adapter USB-TTL 3,3 V (CH340/CP2102) ke header PCB `X2` (**jangan hubungkan pin VCC**):

| USB-TTL | Header B860H `X2` | Pengaturan Serial |
|---|---|---|
| `GND` | `GND` | `115200 8N1` |
| `TX` | `RXD` | Tanpa flow control |
| `RX` | `TXD` | TTL 3,3 V |

![Pinout Header UART X2 B860H](../assets/b860h_uart_pinout.png)

Pantau boot dengan deteksi otomatis status login/hang:

```bash
python tools/diagnostics/serial/boot_monitor.py --port <COM-PORT>
```

---

## Struktur Repositori

```text
STB_B860H/
├── README.md                          # Gambaran umum proyek (Inggris kanonis)
├── LICENSE                            # Lisensi MIT
├── boot/                              # Skrip boot U-Boot aktif (emmc, sd, USB Android)
├── firmware/                          # Biner U-Boot stok/SD, DTB referensi, paket unbrick lawas
│   └── README.md
├── packages/
│   └── b860h_patch/                   # Paket offline prebuilt Wi-Fi (8189fs.ko) + DTB (6.12.114-ophub)
├── tools/
│   ├── flash/                         # Pengunduh image, flasher raw SD/USB Windows, simg2img
│   ├── patch/                         # Auto-patcher Wi-Fi/BT, deployer SSH cerdas, patcher DTB/header/U-Boot
│   ├── system/                        # Optimasi server, kebijakan konsol HDMI, AP darurat, snapshot boot
│   ├── diagnostics/
│   │   ├── ssh/                       # Audit kesehatan, BT/RF, dan optimasi jarak jauh via SSH
│   │   ├── serial/                    # Monitor boot UART, pemulihan & interaksi U-Boot
│   │   └── inspect/                   # Parser offline FDT/DTB dan header kernel ARM64
│   └── vendor/                        # Utilitas pihak ketiga Amlogic (ampack.exe)
└── docs/                              # Dokumentasi Inggris lengkap + cermin Bahasa Indonesia (docs/id/)
```

---

## Indeks Dokumentasi & Keselamatan

- Lihat daftar seluruh panduan di [docs/id/INDEX.id.md](INDEX.id.md) (Bahasa Indonesia) atau [docs/INDEX.md](../INDEX.md) (English).
- **Peringatan eFuse:** Unit ritel B860H memiliki secure boot Amlogic (`[EFUSE_MSG] keynum is 4`). Jangan menimpa sektor bootloader eMMC secara langsung; gunakan RAM chainload atau bypass MicroSD.
- **Peringatan raw disk:** Script di `tools/flash/` menulis sektor mentah ke disk fisik — pastikan nomor drive sudah benar sebelum eksekusi.
- Dirilis di bawah [Lisensi MIT](../../LICENSE).
