> Terjemahan Bahasa Indonesia dari [docs/INDEX.md](../INDEX.md).
> Kembali ke dokumen Inggris: [README.md](../../README.md) · [docs/INDEX.md](../INDEX.md)

# Indeks Dokumentasi Bahasa Indonesia

Seluruh berkas di direktori ini merupakan cermin Bahasa Indonesia dari dokumen Inggris kanonis. Nama berkas dipertahankan identik agar mudah di-diff; blok kode, perintah, nama DTB/U-Boot, ID model, dan path dipertahankan apa adanya. Nilai privat menggunakan placeholder `<...>`.

## Mulai Cepat & Penyiapan Server

| Dokumen ID | Dokumen Inggris | Ringkasan |
|---|---|---|
| [README.id.md](README.id.md) | [README.md](../../README.md) | Gambaran umum repo, matriks kompatibilitas Debian 12/13, dan mulai cepat. |
| [STB_B860H_FULL_SETUP_GUIDE.md](STB_B860H_FULL_SETUP_GUIDE.md) | [STB_B860H_FULL_SETUP_GUIDE.md](../STB_B860H_FULL_SETUP_GUIDE.md) | Panduan penyiapan server produksi lengkap dari flashing sampai auto-patch dan optimasi. |
| [MODERN_ARMBIAN_6X_INSTALL_GUIDE.md](MODERN_ARMBIAN_6X_INSTALL_GUIDE.md) | [MODERN_ARMBIAN_6X_INSTALL_GUIDE.md](../MODERN_ARMBIAN_6X_INSTALL_GUIDE.md) | Panduan instalasi Armbian modern, pembersihan PPPwn, migrasi eMMC, dan MicroSD sebagai penyimpanan. |
| [WIFI_PATCH_GUIDE.md](WIFI_PATCH_GUIDE.md) | [WIFI_PATCH_GUIDE.md](../WIFI_PATCH_GUIDE.md) | Panduan patch driver Wi-Fi RTL8189FS & DTB BT hantu untuk **Debian 12 Bookworm & Debian 13 Trixie** (Kernel 6.12 & 6.18+). |
| [SELF_HEALING_BOOT.md](SELF_HEALING_BOOT.md) | [SELF_HEALING_BOOT.md](../SELF_HEALING_BOOT.md) | Peta SPOF rantai boot, slot cadangan `.good`, dan SOP pembaruan kernel wajib. |

## Referensi Tools & Build

| Dokumen ID | Dokumen Inggris | Ringkasan |
|---|---|---|
| [TOOLS_REFERENCE.md](TOOLS_REFERENCE.md) | [TOOLS_REFERENCE.md](../TOOLS_REFERENCE.md) | Katalog lengkap seluruh script di `tools/` beserta argumen CLI dan variabel environment. |
| [ARMBIAN_BUILD_PREPARATION.md](ARMBIAN_BUILD_PREPARATION.md) | [ARMBIAN_BUILD_PREPARATION.md](../ARMBIAN_BUILD_PREPARATION.md) | Panduan mulai cepat framework build Armbian (`aml-s9xx-box`). |

## Pemulihan eMMC Mati & Riset Hardware

| Dokumen ID | Dokumen Inggris | Ringkasan |
|---|---|---|
| [PERMANENT_SD_BOOT_GUIDE.md](PERMANENT_SD_BOOT_GUIDE.md) | [PERMANENT_SD_BOOT_GUIDE.md](../PERMANENT_SD_BOOT_GUIDE.md) | Panduan bypass boot permanen dari kartu SD untuk unit dengan eMMC mati. |
| [RESEARCH_AND_RECOVERY_GUIDE.md](RESEARCH_AND_RECOVERY_GUIDE.md) | [RESEARCH_AND_RECOVERY_GUIDE.md](../RESEARCH_AND_RECOVERY_GUIDE.md) | Runbook teknis pemulihan boot langsung dari MicroSD dan triase UART. |
| [EMMC_BYPASS_RESEARCH.md](EMMC_BYPASS_RESEARCH.md) | [EMMC_BYPASS_RESEARCH.md](../EMMC_BYPASS_RESEARCH.md) | Riset mendalam BootROM, rantai ATF, injeksi U-Boot, relokasi kernel (`ESR 0x96000210`), dan patch GPIO 76 DTB. |
| [SUMMARY_OF_WORK.md](SUMMARY_OF_WORK.md) | [SUMMARY_OF_WORK.md](../SUMMARY_OF_WORK.md) | Log kronologis investigasi, arsitektur, dan insiden pembaruan kernel. |

Catatan placeholder: `<user>` = nama pengguna Linux Anda; `<stb-password>` / `<hotspot-password>` = kata sandi Anda; `<STB-LAN-IP>` / `<STB-WIFI-IP>` / `<TAILSCALE-IP>` = alamat IP jaringan Anda; `<COM-PORT>` = port serial (mis. `COM5`).
