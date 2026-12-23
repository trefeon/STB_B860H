#!/usr/bin/env python3
"""
Patch generic Amlogic S905X p212 DTB for ZTE B860H SDIO Wi-Fi reset GPIO.

Redirects //sdio-pwrseq reset-gpios from GPIO pin 85 (0x55, p212 stock) to
GPIO pin 76 (0x4c, B860H physical wiring) while preserving the DTB's own
GPIO controller phandle and flags (compatible across Linux 6.x / 7.x DTBs).

Usage:
  python tools/patch/patch_dtb.py <path/to/meson-gxl-s905x-p212.dtb> [--dry-run]
"""
import argparse
import os
import shutil
import struct
import sys

STOCK_PIN = 85    # 0x55 (p212 stock reset-gpios pin)
B860H_PIN = 76    # 0x4c (ZTE B860H reset-gpios pin)


def find_reset_gpios_offset(filepath):
    try:
        with open(filepath, "rb") as f:
            data = f.read()
        if len(data) < 40:
            return None
        (
            magic,
            totalsize,
            off_dt_struct,
            off_dt_strings,
            off_mem_rsvmap,
            version,
            last_comp_version,
            boot_cpuid_phys,
            size_dt_strings,
            size_dt_struct,
        ) = struct.unpack(">IIIIIIIIII", data[:40])
        if magic != 0xD00DFEED:
            print(f"ERROR: Invalid FDT magic 0x{magic:08x} (expected 0xd00dfeed)")
            return None

        strings_data = data[off_dt_strings : off_dt_strings + size_dt_strings]
        struct_data = data[off_dt_struct : off_dt_struct + size_dt_struct]

        idx = 0
        node_stack = []
        while idx < len(struct_data):
            token = struct.unpack(">I", struct_data[idx : idx + 4])[0]
            idx += 4
            if token == 1:  # FDT_BEGIN_NODE
                end = struct_data.find(b"\x00", idx)
                name = struct_data[idx:end].decode("ascii", errors="ignore")
                node_stack.append(name)
                idx = ((end + 1) + 3) & ~3
            elif token == 2:  # FDT_END_NODE
                if node_stack:
                    node_stack.pop()
            elif token == 3:  # FDT_PROP
                val_len, name_off = struct.unpack(">II", struct_data[idx : idx + 8])
                p_end = strings_data.find(b"\x00", name_off)
                prop_name = strings_data[name_off:p_end].decode("ascii", errors="ignore")
                current_path = "/" + "/".join(n for n in node_stack if n)
                if current_path == "/sdio-pwrseq" and prop_name == "reset-gpios":
                    return off_dt_struct + idx + 8, val_len
                idx += 8 + val_len
                idx = (idx + 3) & ~3
            elif token == 4:  # FDT_NOP
                pass
            elif token == 9:  # FDT_END
                break
    except Exception as e:
        print(f"Error parsing DTB: {e}")
    return None


def patch_dtb(filepath, dry_run=False):
    if not os.path.exists(filepath):
        print(f"ERROR: DTB file not found: {filepath}")
        return False

    print(f"Target DTB: {filepath}")
    loc = find_reset_gpios_offset(filepath)
    if loc is None:
        print("ERROR: Could not locate /sdio-pwrseq reset-gpios in DTB.")
        return False

    offset, val_len = loc
    if val_len != 12:
        print(f"ERROR: Unexpected reset-gpios length {val_len} (expected 12 bytes).")
        return False

    print(f"Found /sdio-pwrseq reset-gpios at file offset: {offset} (0x{offset:x})")

    with open(filepath, "rb") as f:
        f.seek(offset)
        current_bytes = f.read(12)

    phandle, pin, flags = struct.unpack(">III", current_bytes)
    print(f"Current cells: phandle=0x{phandle:x}, pin={pin} (0x{pin:x}), flags=0x{flags:x}")

    if pin == B860H_PIN:
        print("DTB is already patched for B860H (pin 76 / 0x4c).")
        return True

    if pin != STOCK_PIN:
        print(
            f"ERROR: Unexpected GPIO pin {pin} (0x{pin:x}); expected stock p212 pin {STOCK_PIN} (0x{STOCK_PIN:x})."
        )
        return False

    new_bytes = struct.pack(">III", phandle, B860H_PIN, flags)

    if dry_run:
        print(f"[DRY-RUN] Would write {new_bytes.hex()} (pin {STOCK_PIN} -> {B860H_PIN}) at 0x{offset:x}.")
        return True

    backup_path = filepath + ".bak"
    if not os.path.exists(backup_path):
        print(f"Creating backup: {backup_path}")
        shutil.copy2(filepath, backup_path)
    else:
        print(f"Backup already exists: {backup_path}")

    print(f"Patching reset-gpios pin {STOCK_PIN} (0x{STOCK_PIN:x}) -> {B860H_PIN} (0x{B860H_PIN:x}) (preserving phandle 0x{phandle:x})...")
    with open(filepath, "r+b") as f:
        f.seek(offset)
        f.write(new_bytes)
        f.flush()
        os.fsync(f.fileno())

    with open(filepath, "rb") as f:
        f.seek(offset)
        verified = f.read(12)

    if verified == new_bytes:
        print("Verification SUCCESS! DTB patched cleanly.")
        return True

    print(f"Verification FAILED: expected {new_bytes.hex()}, got {verified.hex()}")
    return False


def main():
    parser = argparse.ArgumentParser(
        description="Patch /sdio-pwrseq reset-gpios in meson-gxl-s905x-p212.dtb from pin 85 (0x55) to 76 (0x4c)."
    )
    parser.add_argument("dtb_path", help="Path to the DTB file to patch in place")
    parser.add_argument("--dry-run", action="store_true", help="Inspect offset and cells without modifying file")
    args = parser.parse_args()
    sys.exit(0 if patch_dtb(args.dtb_path, dry_run=args.dry_run) else 1)


if __name__ == "__main__":
    main()
