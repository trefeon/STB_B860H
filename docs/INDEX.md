# Documentation Index (English Canonical)

> **Bahasa Indonesia:** [docs/id/INDEX.id.md](id/INDEX.id.md) · [docs/id/README.id.md](id/README.id.md)

## Getting Started & Production Setup

| Guide | Purpose |
|---|---|
| [STB B860H Full Setup Guide](STB_B860H_FULL_SETUP_GUIDE.md) | End-to-end headless server setup (Armbian on eMMC, MicroSD internal storage, deterministic boot, HDMI policy, hotspot failover, optimizations). |
| [Modern Armbian 6.x Install Guide](MODERN_ARMBIAN_6X_INSTALL_GUIDE.md) | Detailed walkthrough: PPPwn cleanup, Armbian install, eMMC migration, swap/storage setup, and troubleshooting playbook. |
| [Wi-Fi & DTB Patch Guide](WIFI_PATCH_GUIDE.md) | Realtek RTL8189FS (`8189fs`) driver & phantom Broadcom BT fix across **Debian 12 Bookworm & Debian 13 Trixie** (Kernel 6.12 LTS & 6.18+). |
| [Self-Healing Boot](SELF_HEALING_BOOT.md) | Boot-chain SPOF map, known-good fallback slot (`.good`), and mandatory kernel update SOP. |

## Tools & Build Reference

| Guide | Purpose |
|---|---|
| [Tools Reference](TOOLS_REFERENCE.md) | Complete catalog of every script under `tools/` (`flash`, `patch`, `system`, `diagnostics`) with CLI flags and env vars. |
| [Armbian Build Preparation](ARMBIAN_BUILD_PREPARATION.md) | Quick-start guide for building custom `aml-s9xx-box` Armbian images from upstream source. |
| [Offline Patch Bundle README](../packages/b860h_patch/README.md) | Prebuilt `8189fs.ko` vermagic details and offline installer contract. |
| [Firmware Inventory](../firmware/README.md) | Bootloader binaries, stock reference DTB, and legacy unbrick artifacts. |

## Dead eMMC Recovery & Hardware Research

| Guide | Purpose |
|---|---|
| [Permanent SD Boot Guide](PERMANENT_SD_BOOT_GUIDE.md) | Hardware/MicroSD bypass guide for B860H boards with dead internal eMMC. |
| [Research & Recovery Guide](RESEARCH_AND_RECOVERY_GUIDE.md) | Technical recovery runbook for direct MicroSD Armbian boot and UART triage. |
| [eMMC Bypass Research](EMMC_BYPASS_RESEARCH.md) | Deep dive into Amlogic BootROM, ATF chain, raw U-Boot injection, ARM64 `text_offset` crash (`ESR 0x96000210`), and GPIO 76 DTB patching. |
| [Summary of Work](SUMMARY_OF_WORK.md) | Chronological log of architecture decisions, kernel update incidents, and live hardware findings. |
