#!/usr/bin/env bash
# ==============================================================================
# Clean Full Wipe Flasher for Realme GT Neo 2T (RMX3357)
# Firmware: OxygenOS 13 Hybrid Port (All 15 Logical Partitions)
# Kernel: NeoCore Linux 4.19.191+ v2026.10.30 (KernelSU-Next v3.4.2 UAPI 5)
# Mode: Full Wipe (Erase userdata, metadata, misc)
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="/mnt/data/port-oxygenos13-rmx3357"
IMAGES_DIR="${IMAGES_DIR:-${BASE_DIR}/images}"

VBMETA_IMG="${IMAGES_DIR}/vbmeta.img"
VBMETA_SYS_IMG="${IMAGES_DIR}/vbmeta_system.img"
VBMETA_VEND_IMG="${IMAGES_DIR}/vbmeta_vendor.img"
BOOT_IMG="${IMAGES_DIR}/boot-rmx3357-working-v13.img"
SUPER_IMG="${IMAGES_DIR}/super_final.img"
METADATA_IMG="${IMAGES_DIR}/metadata.img"

echo "======================================================================"
echo "    OxygenOS 13 Clean Flasher (Full Wipe) for Realme GT Neo 2T        "
echo "======================================================================"

for f in "$VBMETA_IMG" "$VBMETA_SYS_IMG" "$VBMETA_VEND_IMG" "$BOOT_IMG" "$SUPER_IMG" "$METADATA_IMG"; do
    if [[ ! -f "$f" ]]; then
        echo "[ERROR] Missing critical image: $f"
        exit 1
    fi
    echo "[+] Found: $(basename "$f") ($(stat -c%s "$f") bytes)"
done

# Check device connection
echo "[*] Checking device connection..."
FASTBOOT_DEV=$(fastboot devices | awk '{print $1}' | head -n 1 || true)

if [[ -z "${FASTBOOT_DEV}" ]]; then
    if command -v adb &>/dev/null; then
        ADB_DEV=$(adb devices | grep -w "device" | awk '{print $1}' | head -n 1 || true)
        if [[ -n "${ADB_DEV}" ]]; then
            echo "[*] Device in ADB (${ADB_DEV}). Rebooting to bootloader..."
            adb -s "${ADB_DEV}" reboot bootloader
            echo "[*] Waiting for Fastboot..."
            while true; do
                sleep 2
                FASTBOOT_DEV=$(fastboot devices | awk '{print $1}' | head -n 1 || true)
                if [[ -n "${FASTBOOT_DEV}" ]]; then
                    break
                fi
                echo -n "."
            done
            echo ""
        fi
    fi
fi

if [[ -z "${FASTBOOT_DEV}" ]]; then
    echo "[ERROR] Device not found in fastboot mode!"
    exit 1
fi

echo "[+] Target fastboot device: ${FASTBOOT_DEV}"

echo "[1/5] Flashing AVB 2.0 Disabled VBMeta Triple..."
fastboot flash vbmeta "${VBMETA_IMG}"
fastboot flash vbmeta_system "${VBMETA_SYS_IMG}"
fastboot flash vbmeta_vendor "${VBMETA_VEND_IMG}"

echo "[2/5] Flashing Latest NeoCore Kernel v2026.10.30..."
fastboot flash boot "${BOOT_IMG}"

echo "[3/5] Flashing Monolithic Super Image (super_final.img)..."
fastboot -S 64M flash super "${SUPER_IMG}"

echo "[4/5] Formatting Userdata & Metadata (Clean Factory Reset)..."
fastboot erase metadata
fastboot flash metadata "${METADATA_IMG}"
fastboot erase userdata
fastboot format:f2fs userdata || fastboot format userdata || true
fastboot erase misc

echo "[5/5] Flashing Complete! Rebooting into fresh OxygenOS 13..."
fastboot reboot

echo "[SUCCESS] Device rebooted into clean OxygenOS 13."
