#!/usr/bin/env bash
# ==============================================================================
# Auto-Patch Script for ZTE ZXV10 B860H (Amlogic S905X) on Armbian / Debian
# Supports: Debian 12 (Bookworm) & Debian 13 (Trixie), Linux 6.12 LTS & 6.18+
#           Both Ophub (*-ophub) and Official Armbian (*-meson64) kernels
# Target:   Realtek RTL8189FS Wi-Fi Driver (8189fs.ko) & Phantom BT DTB Cleanup
#
# Usage:
#   sudo bash auto_patch_wifi_bt.sh [--skip-dtb] [--keep-bt]
#
# Optional environment overrides:
#   HEADERS_TARBALL=/path/to/deb-X.Y.Z.tar.gz   Use local Ophub headers tarball
#   DRIVER_REPO=https://github.com/gustiarto/rtl8189fs-armbian.git
#   DRIVER_DIR=/path/to/local/rtl8189fs         Build from local driver checkout
# ==============================================================================
set -euo pipefail

SKIP_DTB=0
KEEP_BT=0
for arg in "$@"; do
    case "$arg" in
        --skip-dtb) SKIP_DTB=1 ;;
        --keep-bt)  KEEP_BT=1 ;;
        -h|--help)
            sed -n '2,16p' "$0" | sed 's/^# {0,1}//'
            exit 0
            ;;
        *)
            echo "[-] Unknown option: $arg" >&2
            exit 1
            ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    echo "[-] Error: This script must be run as root (e.g. sudo bash $0)" >&2
    exit 1
fi

KERNEL_VER="$(uname -r)"
BASE_KVER="${KERNEL_VER%%-*}"
OS_PRETTY="Unknown Linux"
OS_CODENAME="unknown"
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    OS_PRETTY="${PRETTY_NAME:-Unknown Linux}"
    OS_CODENAME="${VERSION_CODENAME:-unknown}"
fi

WORK_DIR="$(mktemp -d /tmp/b860h-wifi-patch.XXXXXX)"
cleanup() {
    rm -rf "${WORK_DIR}"
}
trap cleanup EXIT

echo "=========================================================="
echo "  B860H Wi-Fi (RTL8189FS) & Bluetooth Auto-Patch Tool"
echo "  OS:             ${OS_PRETTY} (${OS_CODENAME})"
echo "  Kernel Version: ${KERNEL_VER} (base: ${BASE_KVER})"
echo "=========================================================="

# 1. Install Build Dependencies
echo "[1/6] Installing build dependencies..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y --no-install-recommends \
    build-essential git curl wget ca-certificates \
    device-tree-compiler bc kmod libssl-dev

# 2. Setup Kernel Headers (Ophub & Official Armbian / Debian)
echo "[2/6] Checking kernel build headers..."
KSRC="/lib/modules/${KERNEL_VER}/build"
if [ ! -d "${KSRC}" ]; then
    if [ -n "${HEADERS_TARBALL:-}" ]; then
        echo "[*] Installing headers from local tarball: ${HEADERS_TARBALL}"
        mkdir -p "${WORK_DIR}/headers"
        tar -xzf "${HEADERS_TARBALL}" -C "${WORK_DIR}/headers"
        find "${WORK_DIR}/headers" -name 'linux-headers*.deb' -exec dpkg -i --force-depends {} +
    elif [[ "${KERNEL_VER}" == *-ophub* ]]; then
        echo "[*] Ophub kernel detected. Downloading headers for ${BASE_KVER}..."
        mkdir -p "${WORK_DIR}/headers"
        DOWNLOADED=0
        for TAG in kernel_stable kernel_beta kernel_flippy; do
            URL="https://github.com/ophub/kernel/releases/download/${TAG}/deb-${BASE_KVER}.tar.gz"
            echo "    Trying ${TAG}/deb-${BASE_KVER}.tar.gz ..."
            if curl -fsSL --retry 2 -o "${WORK_DIR}/deb-${BASE_KVER}.tar.gz" "${URL}"; then
                DOWNLOADED=1
                break
            fi
        done
        if [ "${DOWNLOADED}" -ne 1 ]; then
            echo "[-] Could not download deb-${BASE_KVER}.tar.gz from ophub/kernel releases." >&2
            echo "    Ophub rotates older point releases out of kernel_stable." >&2
            echo "    Fix: run 'sudo armbian-update' to move to a current point release," >&2
            echo "    or pass HEADERS_TARBALL=/path/to/deb-${BASE_KVER}.tar.gz." >&2
            exit 1
        fi
        tar -xzf "${WORK_DIR}/deb-${BASE_KVER}.tar.gz" -C "${WORK_DIR}/headers"
        find "${WORK_DIR}/headers" -name 'linux-headers*.deb' -exec dpkg -i --force-depends {} +
    else
        echo "[*] Non-Ophub kernel detected. Installing headers via APT..."
        if ! apt-get install -y "linux-headers-${KERNEL_VER}"; then
            case "${KERNEL_VER}" in
                *-edge-meson64)    apt-get install -y linux-headers-edge-meson64 ;;
                *-current-meson64) apt-get install -y linux-headers-current-meson64 ;;
                *-vendor-meson64)  apt-get install -y linux-headers-vendor-meson64 ;;
                *)
                    echo "[-] Unable to install headers for ${KERNEL_VER} via APT." >&2
                    exit 1
                    ;;
            esac
        fi
    fi
fi

if [ ! -d "${KSRC}" ]; then
    echo "[-] Kernel headers directory still missing: ${KSRC}" >&2
    exit 1
fi

# 3. Kernel Headers Compatibility (GCC 12/13 on Bookworm, GCC 14+ on Trixie)
echo "[3/6] Checking kernel headers compatibility for host toolchain..."
GCC_MAJOR="$(gcc -dumpversion | cut -d. -f1)"
echo "    Host GCC major version: ${GCC_MAJOR}"

if [ "${GCC_MAJOR}" -lt 14 ] && grep -q -- "-fmin-function-alignment=" "${KSRC}/Makefile" 2>/dev/null; then
    echo "[*] Patching -fmin-function-alignment= -> -falign-functions= for GCC ${GCC_MAJOR}..."
    sed -i 's/-fmin-function-alignment=/-falign-functions=/g' "${KSRC}/Makefile"
fi

if [ -x "${KSRC}/scripts/mod/modpost" ]; then
    if ! "${KSRC}/scripts/mod/modpost" --help >/dev/null 2>&1; then
        echo "[*] Recompiling scripts/mod/modpost natively for host libc..."
        MOD_SRCS=(scripts/mod/modpost.c scripts/mod/file2alias.c scripts/mod/sumversion.c)
        [ -f "${KSRC}/scripts/mod/symsearch.c" ] && MOD_SRCS+=(scripts/mod/symsearch.c)
        (cd "${KSRC}" && gcc -O2 -Iscripts/include -o scripts/mod/modpost "${MOD_SRCS[@]}")
    fi
fi

# 4. Fetch & Patch RTL8189FS Driver Source
echo "[4/6] Fetching and preparing RTL8189FS driver source..."
DRIVER_REPO="${DRIVER_REPO:-https://github.com/gustiarto/rtl8189fs-armbian.git}"
SRC_DIR="${WORK_DIR}/rtl8189fs"
if [ -n "${DRIVER_DIR:-}" ] && [ -d "${DRIVER_DIR}" ]; then
    cp -a "${DRIVER_DIR}" "${SRC_DIR}"
else
    git clone --depth 1 "${DRIVER_REPO}" "${SRC_DIR}"
fi
cd "${SRC_DIR}"

# Detect Linux 6.12.y LTS backport of set_monitor_channel(wiphy, net_device, chandef)
if [ -f "${KSRC}/include/net/cfg80211.h" ] && \
   grep -A3 'int[[:space:]]*(\*set_monitor_channel)' "${KSRC}/include/net/cfg80211.h" 2>/dev/null | grep -q 'struct net_device'; then
    if grep -q "KERNEL_VERSION(6, 13, 0)" os_dep/linux/ioctl_cfg80211.c; then
        echo "[*] Applying set_monitor_channel net_device compat patch for 6.12+..."
        sed -i 's/KERNEL_VERSION(6, 13, 0)/KERNEL_VERSION(6, 12, 0)/g' os_dep/linux/ioctl_cfg80211.c
    fi
fi

# Remove deprecated EXTRA_CFLAGS / EXTRA_LDFLAGS tail lines dropped in Linux 6.15+ Kbuild
sed -i '/^EXTRA_CFLAGS +=/d; /^EXTRA_LDFLAGS +=/d' Makefile

# 5. Compile and Install 8189fs.ko
echo "[5/6] Compiling 8189fs.ko using $(nproc) cores..."
make clean >/dev/null 2>&1 || true
GCC_COMPAT_FLAGS="-Wno-error=incompatible-pointer-types -Wno-error=implicit-function-declaration -Wno-error=int-conversion -Wno-error=missing-prototypes"
make -j"$(nproc)" ARCH=arm64 KSRC="${KSRC}" USER_EXTRA_CFLAGS="${GCC_COMPAT_FLAGS}"

TARGET_DIR="/lib/modules/${KERNEL_VER}/kernel/drivers/net/wireless/realtek/rtl8189fs"
mkdir -p "${TARGET_DIR}"
install -m 644 8189fs.ko "${TARGET_DIR}/8189fs.ko"
depmod -a "${KERNEL_VER}"

# Persist module auto-load (Debian 12 Bookworm & Debian 13 Trixie standard)
mkdir -p /etc/modules-load.d
echo "8189fs" > /etc/modules-load.d/8189fs.conf

modprobe -r 8189fs 2>/dev/null || true
modprobe 8189fs
echo "    [OK] Installed ${TARGET_DIR}/8189fs.ko and loaded module."

# 6. Patch Active Device Tree to Disable Phantom Broadcom Bluetooth Timeout
if [ "${SKIP_DTB}" -eq 0 ]; then
    echo "[6/6] Patching Device Tree (disabling phantom brcm,bcm43438-bt node)..."
    DTB_REL=""
    if [ -f /boot/uEnv.txt ]; then
        DTB_REL="$(awk -F= '/^FDT=/{print $2; exit}' /boot/uEnv.txt | tr -d '\r[:space:]')"
    elif [ -f /boot/armbianEnv.txt ]; then
        DTB_REL="$(awk -F= '/^fdtfile=/{print $2; exit}' /boot/armbianEnv.txt | tr -d '\r[:space:]')"
        [ -n "${DTB_REL}" ] && [[ "${DTB_REL}" != /dtb/* ]] && DTB_REL="/dtb/${DTB_REL}"
    fi
    [ -z "${DTB_REL}" ] && DTB_REL="/dtb/amlogic/meson-gxl-s905x-b860h.dtb"
    [[ "${DTB_REL}" != /* ]] && DTB_REL="/${DTB_REL}"
    FULL_DTB="/boot${DTB_REL}"

    if [ -f "${FULL_DTB}" ]; then
        dtc -I dtb -O dts -o "${WORK_DIR}/target.dts" "${FULL_DTB}" 2>/dev/null
        if grep -q 'compatible = "brcm,bcm43438-bt";' "${WORK_DIR}/target.dts"; then
            awk '
                /bluetooth[[:space:]]*\{/ { in_bt = 1; has_brcm = 0; buf = $0 "\n"; next }
                in_bt {
                    if (/compatible = "brcm,bcm43438-bt";/) has_brcm = 1
                    if (/\};/) {
                        if (has_brcm) {
                            if (buf ~ /status = "[^"]*";/) {
                                gsub(/status = "[^"]*";/, "status = \"disabled\";", buf)
                            } else {
                                buf = buf "\t\t\t\t\tstatus = \"disabled\";\n"
                            }
                        }
                        printf "%s%s\n", buf, $0
                        in_bt = 0; buf = ""
                        next
                    }
                    buf = buf $0 "\n"
                    next
                }
                { print }
            ' "${WORK_DIR}/target.dts" > "${WORK_DIR}/patched.dts"

            if ! cmp -s "${WORK_DIR}/target.dts" "${WORK_DIR}/patched.dts"; then
                cp -n "${FULL_DTB}" "${FULL_DTB}.orig.bak" 2>/dev/null || true
                cp -f "${FULL_DTB}" "${FULL_DTB}.bak"
                dtc -I dts -O dtb -o "${FULL_DTB}" "${WORK_DIR}/patched.dts" 2>/dev/null
                echo "    [OK] Disabled phantom Broadcom BT node in ${FULL_DTB}."
            else
                echo "    [OK] Broadcom BT node already disabled in ${FULL_DTB}."
            fi
        else
            echo "    [OK] No phantom brcm,bcm43438-bt node found in ${FULL_DTB}."
        fi
    else
        echo "    [WARN] Active DTB not found at ${FULL_DTB}; skipping DTB patch."
    fi
else
    echo "[6/6] Skipping DTB patch (--skip-dtb)."
fi

if [ "${KEEP_BT}" -eq 0 ]; then
    systemctl stop bluetooth.service 2>/dev/null || true
    systemctl disable bluetooth.service 2>/dev/null || true
    systemctl mask bluetooth.service 2>/dev/null || true
    cat > /etc/modprobe.d/blacklist-bluetooth.conf << 'BT_EOF'
# Blacklist phantom Broadcom Bluetooth hardware absent on ZTE B860H
blacklist hci_uart
blacklist btbcm
BT_EOF
fi

echo "=========================================================="
echo "  [OK] Auto-Patch Completed Successfully!"
echo "  - Wi-Fi Driver: 8189fs loaded (${KERNEL_VER})"
echo "  - Auto-load:    /etc/modules-load.d/8189fs.conf"
echo "  - Interface:"
ip -br addr show wlan0 2>/dev/null || ip link show wlan0 2>/dev/null || echo "    (wlan0 not yet up; reboot to apply DTB changes)"
echo "=========================================================="
