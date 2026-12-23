#!/usr/bin/env bash
# Turnkey Instant Wi-Fi & Bluetooth Offline Installer for ZTE B860H
# Prebuilt binary target: Linux 6.12.114-ophub (aarch64)
# For newer kernels (Debian 13 Trixie 6.12.122+ / 6.18.x), use tools/patch/auto_patch_wifi_bt.sh.

set -euo pipefail

FORCE=0
SKIP_DTB=0
KEEP_BT=0
for arg in "$@"; do
    case "$arg" in
        --force)    FORCE=1 ;;
        --skip-dtb) SKIP_DTB=1 ;;
        --keep-bt)  KEEP_BT=1 ;;
        -h|--help)
            echo "Usage: bash install.sh [--force] [--skip-dtb] [--keep-bt]"
            exit 0
            ;;
        *)
            echo "[-] Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KERNEL_VER="$(uname -r)"
DEST_MOD_DIR="/lib/modules/${KERNEL_VER}/kernel/drivers/net/wireless/realtek/rtl8189fs"
DTB_DIR="/boot/dtb/amlogic"
DTB_TARGET="${DTB_DIR}/meson-gxl-s905x-b860h.dtb"
KO_SRC="${SCRIPT_DIR}/8189fs.ko"

if [ ! -f "${KO_SRC}" ]; then
    echo "[-] Error: 8189fs.ko not found in ${SCRIPT_DIR}" >&2
    exit 1
fi

KO_VERMAGIC=""
if command -v modinfo >/dev/null 2>&1; then
    KO_VERMAGIC="$(modinfo -F vermagic "${KO_SRC}" 2>/dev/null | awk '{print $1}')"
fi
if [ -z "${KO_VERMAGIC}" ]; then
    KO_VERMAGIC="$(grep -ao 'vermagic=[^ ]*' "${KO_SRC}" | head -n1 | cut -d= -f2 || true)"
fi

echo "============================================================"
echo " B860H Offline Wi-Fi & Bluetooth Patch Installer"
echo " Running Kernel:  ${KERNEL_VER}"
echo " Bundle Vermagic: ${KO_VERMAGIC:-unknown}"
echo "============================================================"

if [ -n "${KO_VERMAGIC}" ] && [ "${KO_VERMAGIC}" != "${KERNEL_VER}" ] && [ "${FORCE}" -ne 1 ]; then
    echo "[-] Kernel mismatch: prebuilt 8189fs.ko is for '${KO_VERMAGIC}'," >&2
    echo "    but this STB is running '${KERNEL_VER}'." >&2
    echo "    Use on-device compiler instead (supports Debian 12/13 & 6.12/6.18+):" >&2
    echo "      sudo bash tools/patch/auto_patch_wifi_bt.sh" >&2
    echo "    Or from your PC: bash tools/patch/ship_patch.sh stb --compile" >&2
    exit 1
fi

# 1. Install pre-compiled 8189fs.ko module
echo "1. Installing pre-compiled 8189fs.ko..."
sudo mkdir -p "${DEST_MOD_DIR}"
sudo install -m 644 "${KO_SRC}" "${DEST_MOD_DIR}/8189fs.ko"
sudo depmod -a "${KERNEL_VER}"

# Enable auto-load (Debian 12 Bookworm & Debian 13 Trixie standard)
sudo mkdir -p /etc/modules-load.d
echo "8189fs" | sudo tee /etc/modules-load.d/8189fs.conf > /dev/null

sudo modprobe -r 8189fs 2>/dev/null || true
sudo modprobe 8189fs
echo "   [OK] Module 8189fs installed and loaded."

# 2. Install pre-patched DTB (disables phantom Broadcom BT to eliminate 15s boot timeout)
if [ "${SKIP_DTB}" -eq 0 ] && [ -f "${SCRIPT_DIR}/meson-gxl-s905x-b860h.dtb" ]; then
    echo "2. Installing pre-patched B860H Device Tree (DTB)..."
    if [ -f "${DTB_TARGET}" ]; then
        sudo cp -n "${DTB_TARGET}" "${DTB_TARGET}.orig.bak" 2>/dev/null || true
    fi
    sudo mkdir -p "${DTB_DIR}"
    sudo cp -f "${SCRIPT_DIR}/meson-gxl-s905x-b860h.dtb" "${DTB_TARGET}"
    echo "   [OK] Pre-patched DTB installed to ${DTB_TARGET}."
fi

# 3. Disable phantom Bluetooth services & kernel modules
if [ "${KEEP_BT}" -eq 0 ]; then
    echo "3. Disabling phantom Bluetooth services and modules..."
    sudo systemctl stop bluetooth.service 2>/dev/null || true
    sudo systemctl disable bluetooth.service 2>/dev/null || true
    sudo systemctl mask bluetooth.service 2>/dev/null || true

    sudo tee /etc/modprobe.d/blacklist-bluetooth.conf > /dev/null << 'BT_EOF'
# Blacklist phantom Broadcom Bluetooth hardware absent on ZTE B860H
blacklist hci_uart
blacklist btbcm
BT_EOF
    echo "   [OK] Bluetooth service masked and unused modules blacklisted."
fi

echo "============================================================"
echo " Patch successfully applied!"
echo " Wi-Fi interface (wlan0):"
ip -br addr show wlan0 2>/dev/null || ip link show wlan0 2>/dev/null || true
echo "============================================================"
