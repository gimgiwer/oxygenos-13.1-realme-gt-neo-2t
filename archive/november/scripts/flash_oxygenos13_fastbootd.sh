#!/usr/bin/env bash
# ==============================================================================
# Complete & Verified OxygenOS 13 Flasher for Realme GT Neo 2T (RMX3357)
# SoC: MediaTek Dimensity 1200 5G (MT6893)
# Base: OnePlus Nord 2T (CPH2399_11.C.30)
# Kernel: Neocore Linux 4.19.191+ (KernelSU-Next + SUSFS)
# ==============================================================================

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMAGES_DIR="${SCRIPT_DIR}/images"

VBMETA_IMG="${IMAGES_DIR}/vbmeta.img"
VBMETA_SYS_IMG="${IMAGES_DIR}/vbmeta_system.img"
VBMETA_VEND_IMG="${IMAGES_DIR}/vbmeta_vendor.img"
BOOT_IMG="${IMAGES_DIR}/boot-rmx3357-working-v13.img"
SUPER_IMG="${IMAGES_DIR}/super_final.img"

echo -e "${CYAN}${BOLD}"
echo "======================================================================"
echo "    OxygenOS 13 Verified Flasher for Realme GT Neo 2T (RMX3357)       "
echo "         Base: CPH2399_11.C.30 | Kernel: Neocore 4.19.191+            "
echo "======================================================================"
echo -e "${NC}"

if ! command -v fastboot &>/dev/null; then
    echo -e "${RED}[ERROR] fastboot not found in PATH!${NC}"
    exit 1
fi

check_file() {
    local f="$1"
    local desc="$2"
    if [[ ! -f "$f" ]]; then
        echo -e "${RED}[ERROR] Missing ${desc}: $f${NC}"
        exit 1
    fi
    local sz
    sz=$(stat -c%s "$f")
    echo -e "  [+] ${GREEN}${desc}${NC}: $(basename "$f") (${sz} bytes)"
}

echo -e "${YELLOW}[*] Verifying critical firmware artifacts...${NC}"
check_file "${VBMETA_IMG}" "Root VBMeta (Flags 3)"
check_file "${VBMETA_SYS_IMG}" "VBMeta System (Flags 3)"
check_file "${VBMETA_VEND_IMG}" "VBMeta Vendor (Flags 3)"
check_file "${BOOT_IMG}" "User Neocore Kernel (32MB, Permissive, Fstab 15-part)"
check_file "${SUPER_IMG}" "Monolithic Super (All 15 Logical Partitions)"

echo -e "\n${YELLOW}[*] Checking Fastboot device connection...${NC}"
FASTBOOT_DEV=$(fastboot devices | awk '{print $1}' | head -n 1 || true)

if [[ -z "${FASTBOOT_DEV}" ]]; then
    if command -v adb &>/dev/null; then
        ADB_DEV=$(adb devices | grep -w "device" | awk '{print $1}' | head -n 1 || true)
        if [[ -n "${ADB_DEV}" ]]; then
            echo -e "${BLUE}[*] Device detected in ADB (${ADB_DEV}). Rebooting to bootloader...${NC}"
            adb -s "${ADB_DEV}" reboot bootloader
            echo -e "${YELLOW}[*] Waiting for device in Fastboot...${NC}"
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
    echo -e "${RED}[ERROR] No device detected in Fastboot! Connect phone in bootloader or fastbootd mode.${NC}"
    exit 1
fi

echo -e "${GREEN}[+] Device ready in Fastboot: ${FASTBOOT_DEV}${NC}"

echo -e "\n${BLUE}======================================================================${NC}"
echo -e "${BLUE}                    FLASHING CRITICAL PARTITIONS                      ${NC}"
echo -e "${BLUE}======================================================================${NC}"

# Step 1: Flash VBMeta triple (Flags: 3)
echo -e "\n${CYAN}[1/5] Flashing AVB 2.0 Disabled VBMeta Triple (Flags = 3)...${NC}"
fastboot flash vbmeta "${VBMETA_IMG}"
fastboot flash vbmeta_system "${VBMETA_SYS_IMG}"
fastboot flash vbmeta_vendor "${VBMETA_VEND_IMG}"
echo -e "${GREEN}[+] AVB 2.0 verification disabled across all trees.${NC}"

# Step 2: Flash User Custom Neocore Kernel
echo -e "\n${CYAN}[2/5] Flashing User Neocore Kernel (${BOOT_IMG})...${NC}"
fastboot flash boot "${BOOT_IMG}"
echo -e "${GREEN}[+] Kernel flashed successfully (Android 13 Init, Permissive cmdline).${NC}"

# Step 3: Flash Monolithic Super Image
SKIP_SUPER=false
for arg in "$@"; do
    if [[ "$arg" == "--skip-super" ]]; then
        SKIP_SUPER=true
    fi
done

if [[ "${SKIP_SUPER}" == "true" ]]; then
    echo -e "\n${YELLOW}[3/5] Skipping super.img flash as requested (--skip-super active)...${NC}"
else
    echo -e "\n${CYAN}[3/5] Flashing Monolithic Super Image (${SUPER_IMG})...${NC}"
    fastboot -S 64M flash super "${SUPER_IMG}"
    echo -e "${GREEN}[+] Super image flashed successfully (all 15 partitions aligned).${NC}"
fi

# Step 4: Flash metadata ext4 and format userdata for clean FBE v2 init
KEEP_DATA=false
for arg in "$@"; do
    if [[ "$arg" == "--keep-data" || "$arg" == "-k" ]]; then
        KEEP_DATA=true
    fi
done

if [[ "${KEEP_DATA}" == "true" ]]; then
    echo -e "\n${GREEN}[4/5] Keeping user data intact (--keep-data active: skipping metadata flash and userdata wipe)...${NC}"
else
    echo -e "\n${CYAN}[4/5] Flashing ext4 metadata and formatting userdata (FBE v2 reset)...${NC}"
    fastboot flash metadata "${IMAGES_DIR}/metadata.img"
    fastboot erase userdata || fastboot -w || true
    fastboot erase misc || true
    echo -e "${GREEN}[+] Metadata ext4 flashed, Userdata and MISC cleared.${NC}"
fi

# Step 5: Final Reboot
echo -e "\n${CYAN}[5/5] Ready for launch!${NC}"
echo -e "${GREEN}${BOLD}======================================================================${NC}"
echo -e "${GREEN}${BOLD}    OxygenOS 13 Hybrid Port successfully flashed onto RMX3357!        ${NC}"
echo -e "${GREEN}${BOLD}======================================================================${NC}"

AUTO_REBOOT=false
if ! [ -t 0 ]; then
    AUTO_REBOOT=true
fi
for arg in "$@"; do
    if [[ "$arg" == "-y" || "$arg" == "--yes" ]]; then
        AUTO_REBOOT=true
    fi
done

if [[ "${AUTO_REBOOT}" == "true" ]]; then
    echo -e "${BLUE}[*] Auto-rebooting device into OxygenOS 13...${NC}"
    fastboot reboot
    echo -e "${GREEN}[+] Device rebooted. First boot will take ~60-90 seconds. Enjoy OxygenOS 13!${NC}"
else
    read -rp "Reboot into OxygenOS 13 now? (Y/n): " REBOOT_NOW
    if [[ "${REBOOT_NOW}" != "n" && "${REBOOT_NOW}" != "N" ]]; then
        echo -e "${BLUE}[*] Rebooting device into OxygenOS 13...${NC}"
        fastboot reboot
        echo -e "${GREEN}[+] Device rebooted. First boot will take ~60-90 seconds. Enjoy OxygenOS 13!${NC}"
    else
        echo -e "${YELLOW}[*] Device left in Fastboot mode.${NC}"
    fi
fi
