#!/usr/bin/env bash
set -euo pipefail

echo "=========================================================="
echo " AUTO-FLASHER DAEMON WAITING FOR FASTBOOT DEVICE..."
echo "=========================================================="

while true; do
    DEV=$(fastboot devices | awk '{print $1}' | head -n 1 || true)
    if [[ -n "${DEV}" ]]; then
        echo "[+] Fastboot device detected: ${DEV}"
        sleep 1
        
        echo "[1/4] Flashing super image..."
        if fastboot flash super /mnt/data/port-oxygenos13-rmx3357/images/super.img; then
            echo "[+] Super flashed successfully!"
            
            echo "[2/4] Flashing metadata..."
            fastboot flash metadata /mnt/data/port-oxygenos13-rmx3357/images/metadata.img || true
            
            echo "[3/4] Erasing userdata and misc..."
            fastboot erase userdata || fastboot -w || true
            fastboot erase misc || true
            
            echo "[4/4] Rebooting into OxygenOS 13.1..."
            fastboot reboot
            echo "=========================================================="
            echo "[+] ALL DONE! Phone is booting into OxygenOS 13.1!"
            echo "=========================================================="
            exit 0
        else
            echo "[-] Flash failed, retrying on next reconnect..."
        fi
    fi
    sleep 0.5
done
