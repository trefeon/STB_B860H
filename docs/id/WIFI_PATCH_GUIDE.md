> Terjemahan Bahasa Indonesia dari [docs/WIFI_PATCH_GUIDE.md](../WIFI_PATCH_GUIDE.md).

# Panduan Patch Wi-Fi (RTL8189FS) & DTB Bluetooth Hantu

**ZTE ZXV10 B860H V1/V2** menggunakan chip Wi-Fi SDIO internal **Realtek RTL8189FS / RTL8189FTV** (`SDIO_ID=024C:F179`) dan **tidak memiliki hardware Bluetooth internal**. Image Armbian/Ophub standar memiliki dua kendala bawaan:

1. **Driver Wi-Fi belum tersedia:** `8189fs` bersifat out-of-tree sehingga tidak ikut terpasang di kernel Ophub Linux 6.x standar.
2. **Boot hang 15 detik / spam dmesg:** DTB stok (`meson-gxl-s905x-b860h.dtb`) masih mendeklarasikan node UART Bluetooth hantu `brcm,bcm43438-bt` yang memperlambat booting.

---

## Matriks Kompatibilitas Debian & Kernel

Yang menentukan apakah `.ko` prebuilt bisa dipakai atau harus compile di perangkat adalah **versi kernel** (bukan nama rilis Debian semata):

| Rilis OS | Kernel | Perintah yang Disarankan | Cara Kerja |
|---|---|---|---|
| **Debian 13 (Trixie)** — Ophub | `6.12.y-ophub` (LTS) | `bash tools/patch/ship_patch.sh stb` | Otomatis compile `8189fs.ko` di STB, hapus suffix `-ophub` saat unduh header, tulis `/etc/modules-load.d/8189fs.conf`, patch DTB aktif |
| **Debian 13 (Trixie)** — Ophub | `6.18.y-ophub` (Current) | `bash tools/patch/ship_patch.sh stb` | Sama seperti di atas; memakai API timer Linux 6.15/6.16 (`timer_delete_sync`, `timer_container_of`), menghapus `EXTRA_CFLAGS` lawas, dan flag kompatibilitas GCC 14 |
| **Debian 12 (Bookworm)** — Ophub | `6.12.114-ophub` | `bash tools/patch/ship_patch.sh stb` | Vermagic cocok persis -> pasang paket offline prebuilt dalam <2 detik (tanpa internet) |
| **Debian 12 (Bookworm)** — Ophub | `6.12.y-ophub` lain | `bash tools/patch/ship_patch.sh stb` | Otomatis compile di STB; patch `-fmin-function-alignment=` untuk GCC 12/13 & rebuild `modpost` bila perlu |
| **Armbian Official** (`aml-s9xx-box`) | `6.12+` / `6.18+` | `sudo bash tools/patch/auto_patch_wifi_bt.sh` | Pasang `linux-headers-*` via APT, baca `/boot/armbianEnv.txt` (`fdtfile=`), build & muat `8189fs` |
| **eMMC Mati** (DTB `p212` generik) | Semua `6.x` / `7.x` | `python tools/patch/patch_dtb.py <path/to/p212.dtb>` | Patch biner agnostik-phandle yang mengubah `/sdio-pwrseq` `reset-gpios` pin `85` -> `76` |

*(Catatan: Armbian official upstream telah mengaktifkan kembali fork `rtl8189fs` di `armbian/build#10092` untuk build `meson64` terbaru; coba `modprobe 8189fs` dulu pada Armbian official sebelum compile.)*

---

## Metode 1: Deploy Cerdas 1 Perintah dari PC (Disarankan)

Jalankan dari root repositori di PC/laptop Anda (butuh akses SSH ke STB):

```bash
# Mode otomatis (default): paket offline jika target 6.12.114-ophub, selain itu compile di STB
bash tools/patch/ship_patch.sh stb

# Paksa compile di perangkat (Debian 13 Trixie, 6.12.122+, 6.18.x)
bash tools/patch/ship_patch.sh stb --compile

# Paksa paket offline prebuilt (khusus 6.12.114-ophub)
bash tools/patch/ship_patch.sh stb --offline

# Pertahankan layanan Bluetooth (jika memakai dongle USB Bluetooth eksternal)
bash tools/patch/ship_patch.sh stb --keep-bt
```

---

## Metode 2: Compile Langsung di STB (Debian 12 Bookworm & Debian 13 Trixie)

Salin [tools/patch/auto_patch_wifi_bt.sh](../../tools/patch/auto_patch_wifi_bt.sh) ke STB lalu jalankan sebagai root:

```bash
sudo bash auto_patch_wifi_bt.sh
```

### Yang Dikerjakan `auto_patch_wifi_bt.sh`

1. **Dependensi:** Memasang `build-essential`, `git`, `curl`, `wget`, `device-tree-compiler`, `bc`, `kmod`, `libssl-dev`.
2. **Kernel headers:**
   - Pada kernel `*-ophub`: membuang suffix `-ophub` (`6.12.122-ophub` -> `6.12.122`) lalu mengunduh `deb-<base>.tar.gz` dari rilis `ophub/kernel` (`kernel_stable`, `kernel_beta`, `kernel_flippy`). Mendukung override offline via `HEADERS_TARBALL=/path/to/deb-X.Y.Z.tar.gz`.
   - Pada Armbian Official / Debian: memasang `linux-headers-$(uname -r)` (atau `linux-headers-{current,edge,vendor}-meson64`) via `apt-get`.
3. **Kompatibilitas toolchain:**
   - GCC `< 14` (Bookworm): mengganti `-fmin-function-alignment=` -> `-falign-functions=` di Makefile kernel headers.
   - GCC `14+` (Trixie): mempertahankan `-fmin-function-alignment=` dan menambahkan `USER_EXTRA_CFLAGS` (`-Wno-error=incompatible-pointer-types -Wno-error=implicit-function-declaration -Wno-error=int-conversion -Wno-error=missing-prototypes`).
   - Hanya meng-compile ulang `scripts/mod/modpost` jika biner bawaan gagal dieksekusi oleh glibc host.
4. **Kompatibilitas driver (`gustiarto/rtl8189fs-armbian`):**
   - Memeriksa langsung `${KSRC}/include/net/cfg80211.h` untuk mendeteksi backport `set_monitor_channel` yang menerima `struct net_device *` pada Linux 6.12.y LTS.
   - Menghapus baris `EXTRA_CFLAGS` / `EXTRA_LDFLAGS` lawas yang sudah dibuang di Kbuild Linux 6.15+.
5. **Auto-load modul:** Memasang `8189fs.ko`, menjalankan `depmod -a`, menulis `/etc/modules-load.d/8189fs.conf` (standar systemd di Debian 12 & Debian 13 Trixie tempat `/etc/modules` sudah obsolete), dan memuat `8189fs`.
6. **Patch DTB terfokus:** Membaca DTB aktif dari `/boot/uEnv.txt` (`FDT=`) atau `/boot/armbianEnv.txt` (`fdtfile=`), mendekompilasi dengan `dtc`, dan menonaktifkan **hanya** blok `bluetooth { ... }` yang mengandung `compatible = "brcm,bcm43438-bt";` (idempoten; membuat cadangan `.orig.bak` & `.bak`).

### Flag & Override Opsional

```bash
# Lewati patch DTB (hanya compile driver)
sudo bash auto_patch_wifi_bt.sh --skip-dtb

# Jangan mask bluetooth.service / blacklist hci_uart & btbcm (untuk dongle BT USB)
sudo bash auto_patch_wifi_bt.sh --keep-bt

# Pakai arsip kernel headers Ophub lokal
sudo HEADERS_TARBALL=/root/deb-6.12.122.tar.gz bash auto_patch_wifi_bt.sh
```

---

## Metode 3: Paket Offline Prebuilt (Khusus `6.12.114-ophub`)

Berkas berada di [packages/b860h_patch/](../../packages/b860h_patch/README.md). Saat `bash packages/b860h_patch/install.sh` dijalankan, installer otomatis membandingkan vermagic `.ko` dengan `uname -r` dan berhenti dengan aman jika tidak cocok.

---

## Metode 4: Patch GPIO DTB `p212` Generik (eMMC Mati)

Saat booting `meson-gxl-s905x-p212.dtb` mainline pada unit B860H dengan eMMC mati, pin reset SDIO Wi-Fi berada di GPIO **76** (`0x4c`), bukan **85** (`0x55`) milik p212:

```bash
# Inspeksi tanpa mengubah file
python tools/patch/patch_dtb.py <BOOT>/dtb/amlogic/meson-gxl-s905x-p212.dtb --dry-run

# Terapkan patch (membuat backup .bak, mempertahankan phandle GPIO asli DTB)
python tools/patch/patch_dtb.py <BOOT>/dtb/amlogic/meson-gxl-s905x-p212.dtb
```

---

## Verifikasi & SOP Pasca-Update Kernel

### Bukti Verifikasi Build & DTB (Debian 13 Trixie ARM64)

Diuji langsung pada **Debian GNU/Linux 13 (trixie)** ARM64 (`gcc (Debian 14.2.0-19) 14.2.0`) terhadap paket resmi Ophub `kernel_stable` (`deb-6.12.122.tar.gz` dan `deb-6.18.68.tar.gz`):

| Target Kernel | Build `8189fs.ko` | Metadata `modinfo` Terverifikasi | Patch DTB Stok `meson-gxl-s905x-b860h.dtb` |
|---|---|---|---|
| **`6.12.122-ophub` (LTS)** | Lolos (`3.0 MB`) | `vermagic: 6.12.122-ophub SMP preempt mod_unload aarch64` · `alias: sdio:c*v024CdF179*` · `depends: cfg80211` | Node hantu `brcm,bcm43438-bt` terkonfirmasi bersebelahan dengan `serial@84dc` (`status = "disabled"`), ditangani bersih oleh patcher `awk` terfokus |
| **`6.18.68-ophub` (Current)** | Lolos (`3.0 MB`) | `vermagic: 6.18.68-ophub SMP preempt mod_unload aarch64` · `alias: sdio:c*v024CdF179*` · `depends: cfg80211` | Patcher `awk` menambahkan `+ status = "disabled";` khusus di node `bluetooth`; recompile `dtc` lolos (`40901 bytes`) |

*(Catatan: Build modul, metadata ABI `vermagic`/`cfg80211`/`sdio`, dan patch DTB telah terverifikasi secara empiris di Debian 13 Trixie ARM64; verifikasi RF boot langsung di hardware baru selesai di Debian 12 Bookworm `6.12.114-ophub` dan menunggu pengujian saat boot langsung di image Trixie.)*

Verifikasi status Wi-Fi dan Bluetooth setelah patch (dan reboot jika DTB berubah):

```bash
ip -br addr show wlan0
nmcli dev wifi list
bash tools/diagnostics/ssh/check_bluetooth.sh stb
```

> **Wajib setelah `armbian-update`:** Update kernel menimpa `/boot/dtb/amlogic/meson-gxl-s905x-b860h.dtb` dan memasang direktori `/lib/modules/<versi-baru>/` tanpa `8189fs.ko`. Selalu jalankan ulang `bash tools/patch/ship_patch.sh stb` lalu perbarui slot cadangan `.good` dengan `sudo bash tools/system/snapshot_boot_good.sh`. Lihat [SELF_HEALING_BOOT.md](SELF_HEALING_BOOT.md).

## Pemecahan Masalah

- **`Could not download deb-X.Y.Z.tar.gz`:** Ophub hanya menyimpan beberapa point release terbaru di `kernel_stable`. Jalankan `sudo armbian-update` ke versi terbaru (`6.12.y` atau `6.18.y`), lalu jalankan ulang `auto_patch_wifi_bt.sh`.
- **`wlan0` belum muncul setelah instalasi pertama:** Reboot sekali agar DTB hasil patch aktif, lalu cek `dmesg | grep -iE '8189|mmc|sdio'`.
- **Scan Wi-Fi macet di setup awal:** Jalankan `sudo armbian-config` -> **Network** -> kembalikan pengaturan jaringan ke default Armbian, lalu reboot.
