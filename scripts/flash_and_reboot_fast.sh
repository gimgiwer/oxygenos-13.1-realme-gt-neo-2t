#!/usr/bin/env bash
set -euo pipefail

echo "Waiting for device in Fastboot..."
while true; do
    if fastboot devices | grep -q 'fastboot'; then
        echo "[+] Fastboot device detected!"
        break
    fi
    sleep 0.2
done

echo "[1/4] Flashing monolithic super image..."
fastboot flash super /mnt/data/port-oxygenos13-rmx3357/images/super.img

echo "[2/4] Flashing metadata..."
fastboot flash metadata /mnt/data/port-oxygenos13-rmx3357/images/metadata.img

echo "[3/4] Erasing userdata and misc..."
fastboot erase userdata || fastboot -w || true
fastboot erase misc || true

echo "[4/4] Rebooting into OxygenOS 13.1..."
fastboot reboot
echo "[+] SUCCESS! Device is booting into OxygenOS 13.1!"
