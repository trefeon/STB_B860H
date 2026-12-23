#!/usr/bin/env bash
# Deploy Wi-Fi (RTL8189FS) & DTB patch to target STB over SSH.
# Automatically selects:
#   - Instant offline bundle (packages/b860h_patch/) when target kernel matches prebuilt vermagic
#   - On-device compiler (tools/patch/auto_patch_wifi_bt.sh) for newer kernels (Debian 13 Trixie / 6.12+ / 6.18+)
#
# Usage:
#   bash tools/patch/ship_patch.sh [ssh_target] [--auto|--offline|--compile] [--skip-dtb] [--keep-bt]

set -euo pipefail

TARGET="stb"
MODE="auto"
PASS_ARGS=()

for arg in "$@"; do
    case "$arg" in
        --auto)     MODE="auto" ;;
        --offline)  MODE="offline" ;;
        --compile)  MODE="compile" ;;
        --skip-dtb|--keep-bt) PASS_ARGS+=("$arg") ;;
        -h|--help)
            sed -n '2,9p' "$0" | sed 's/^# {0,1}//'
            exit 0
            ;;
        -*)
            echo "[-] Unknown option: $arg" >&2
            exit 1
            ;;
        *)
            TARGET="$arg"
            ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
PACKAGE_DIR="${REPO_ROOT}/packages/b860h_patch"
AUTO_SCRIPT="${SCRIPT_DIR}/auto_patch_wifi_bt.sh"

echo "============================================================"
echo " B860H Wi-Fi & DTB Patch Deployer -> '${TARGET}' (mode: ${MODE})"
echo "============================================================"

REMOTE_KVER="$(ssh -n -o BatchMode=yes -o ConnectTimeout=8 "${TARGET}" "uname -r")"
LOCAL_VERMAGIC=""
if [ -f "${PACKAGE_DIR}/8189fs.ko" ]; then
    LOCAL_VERMAGIC="$(grep -ao 'vermagic=[^ ]*' "${PACKAGE_DIR}/8189fs.ko" | head -n1 | cut -d= -f2 || true)"
fi

echo "  Target kernel:  ${REMOTE_KVER}"
echo "  Offline bundle: ${LOCAL_VERMAGIC:-unavailable}"

if [ "${MODE}" = "auto" ]; then
    if [ -n "${LOCAL_VERMAGIC}" ] && [ "${LOCAL_VERMAGIC}" = "${REMOTE_KVER}" ]; then
        MODE="offline"
        echo "  -> Exact kernel match! Using instant offline bundle (<2s)."
    else
        MODE="compile"
        echo "  -> Kernel differs from prebuilt bundle; switching to on-device build (auto_patch_wifi_bt.sh)."
    fi
fi

EXTRA_FLAGS=""
if [ "${#PASS_ARGS[@]}" -gt 0 ]; then
    EXTRA_FLAGS="${PASS_ARGS[*]}"
fi

if [ "${MODE}" = "offline" ]; then
    if [ ! -f "${PACKAGE_DIR}/8189fs.ko" ]; then
        echo "[-] ERROR: ${PACKAGE_DIR}/8189fs.ko not found!" >&2
        exit 1
    fi
    echo "1. Uploading offline patch bundle to ${TARGET}..."
    ssh -o ConnectTimeout=8 "${TARGET}" "mkdir -p /tmp/b860h_patch"
    scp -r "${PACKAGE_DIR}/"* "${TARGET}:/tmp/b860h_patch/"

    echo "2. Running offline installer on ${TARGET}..."
    ssh -t "${TARGET}" "chmod +x /tmp/b860h_patch/install.sh && /tmp/b860h_patch/install.sh ${EXTRA_FLAGS}"

    echo "3. Cleaning up temporary files..."
    ssh "${TARGET}" "rm -rf /tmp/b860h_patch"
else
    echo "1. Uploading auto_patch_wifi_bt.sh to ${TARGET}..."
    scp "${AUTO_SCRIPT}" "${TARGET}:/tmp/auto_patch_wifi_bt.sh"

    echo "2. Building & installing RTL8189FS driver on ${TARGET}..."
    ssh -t "${TARGET}" "chmod +x /tmp/auto_patch_wifi_bt.sh && sudo bash /tmp/auto_patch_wifi_bt.sh ${EXTRA_FLAGS}"

    echo "3. Cleaning up temporary files..."
    ssh "${TARGET}" "rm -f /tmp/auto_patch_wifi_bt.sh"
fi

echo "============================================================"
echo " Deployment complete!"
echo "============================================================"
