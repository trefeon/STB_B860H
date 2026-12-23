#!/usr/bin/env bash
# Download and extract the latest Ophub Armbian server image for ZTE B860H.
# Supports Debian 13 (trixie, default) and Debian 12 (bookworm), kernels 6.12 (LTS) and 6.18.
#
# Usage:
#   bash tools/flash/download_image.sh [dest_dir]
#   bash tools/flash/download_image.sh --release trixie --kernel 6.12 --dest ./images
#   bash tools/flash/download_image.sh --release trixie --kernel 6.18
#   bash tools/flash/download_image.sh --url <direct_img_gz_url> [dest_dir]

set -euo pipefail

RELEASE="trixie"
KERNEL="6.12"
BOARD="s905x-b860h"
DEST_DIR="."
DIRECT_URL=""

while [ "$#" -gt 0 ]; do
    case "$1" in
        --release) RELEASE="$2"; shift 2 ;;
        --kernel)  KERNEL="$2"; shift 2 ;;
        --board)   BOARD="$2"; shift 2 ;;
        --dest)    DEST_DIR="$2"; shift 2 ;;
        --url)     DIRECT_URL="$2"; shift 2 ;;
        -h|--help)
            sed -n '2,10p' "$0" | sed 's/^# {0,1}//'
            exit 0
            ;;
        -*)
            echo "[-] Unknown option: $1" >&2
            exit 1
            ;;
        *)
            DEST_DIR="$1"; shift
            ;;
    esac
done

mkdir -p "${DEST_DIR}"

if [ -n "${DIRECT_URL}" ]; then
    URL="${DIRECT_URL}"
else
    echo "Resolving latest Ophub Armbian image (${BOARD}, Debian ${RELEASE}, kernel ${KERNEL}.x)..."
    API_URL="https://api.github.com/repos/ophub/amlogic-s9xxx-armbian/releases?per_page=15"
    PATTERN="https://github\.com/ophub/amlogic-s9xxx-armbian/releases/download/Armbian_${RELEASE}_arm64_server_[^\"]*/Armbian_[^\"]*_amlogic_${BOARD}_${RELEASE}_${KERNEL}\.[0-9]*_server_[^\"]*\.img\.gz"
    URL="$(curl -fsSL -H "User-Agent: stb-b860h-downloader" "${API_URL}" \
        | grep -oE "${PATTERN}" \
        | sort -V \
        | tail -n 1 || true)"

    if [ -z "${URL}" ]; then
        echo "[-] Could not resolve matching image from GitHub API." >&2
        echo "    Check https://github.com/ophub/amlogic-s9xxx-armbian/releases or pass --url <URL>." >&2
        exit 1
    fi
fi

ASSET_NAME="$(basename "${URL}")"
IMG_FILE="${DEST_DIR}/${ASSET_NAME%.gz}"
GZ_FILE="${DEST_DIR}/${ASSET_NAME}"

echo "Matched: ${ASSET_NAME}"
if [ -f "${IMG_FILE}" ]; then
    echo "${IMG_FILE} already exists ($(du -m "${IMG_FILE}" | cut -f1) MB). Skipping download."
    exit 0
fi

echo "Downloading to ${GZ_FILE} ..."
curl -L --fail --progress-bar -o "${GZ_FILE}" "${URL}"

echo "Verifying checksum (best effort) ..."
if curl -sfL -o "${GZ_FILE}.sha256" "${URL}.sha256"; then
    (cd "${DEST_DIR}" && sha256sum -c "$(basename "${GZ_FILE}").sha256") || {
        echo "[-] CHECKSUM MISMATCH — delete ${GZ_FILE} and retry." >&2
        exit 1
    }
    rm -f "${GZ_FILE}.sha256"
else
    echo "WARNING: no .sha256 published upstream; skipping verification."
fi

echo "Decompressing to ${IMG_FILE} ..."
gunzip -c "${GZ_FILE}" > "${IMG_FILE}"
rm -f "${GZ_FILE}"
echo "Done: ${IMG_FILE} ($(du -m "${IMG_FILE}" | cut -f1) MB)."
