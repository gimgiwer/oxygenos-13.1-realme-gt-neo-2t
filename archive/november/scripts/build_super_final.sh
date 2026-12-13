#!/usr/bin/env bash
set -euo pipefail

BASE="/mnt/data/port-oxygenos13-rmx3357"

# Resolve images directory (PVE actions-runner bind mount, host workstation, or local workspace)
if [ -d "${RUNNER_IMAGES_DIR:-/opt/actions-runner/images}" ]; then
    IMG="${RUNNER_IMAGES_DIR:-/opt/actions-runner/images}"
elif [ -d "${BASE}/images" ]; then
    IMG="${BASE}/images"
elif [ -d "images" ]; then
    IMG="images"
else
    echo "[-] Error: Base partition images directory not found!" >&2
    exit 1
fi

OUTPUT_SUPER="${OUTPUT_SUPER:-${IMG}/super_final.img}"

# Resolve my_engineering and my_company images (from images/ or extracted_ota/)
MY_ENGINEERING="${IMG}/my_engineering.img"
if [ ! -f "${MY_ENGINEERING}" ] && [ -f "${BASE}/extracted_ota/my_engineering.img" ]; then
    MY_ENGINEERING="${BASE}/extracted_ota/my_engineering.img"
fi

MY_COMPANY="${IMG}/my_company.img"
if [ ! -f "${MY_COMPANY}" ] && [ -f "${BASE}/extracted_ota/my_company.img" ]; then
    MY_COMPANY="${BASE}/extracted_ota/my_company.img"
fi

echo "=== Generating Monolithic Super Image: ${OUTPUT_SUPER} ==="
echo "    Partition Sources: ${IMG}"
rm -f "${OUTPUT_SUPER}"

lpmake \
    --metadata-size 65536 \
    --metadata-slots 2 \
    --device-size 10200547328 \
    --block-size 4096 \
    --alignment 524288 \
    --alignment-offset 0 \
    --super-name super \
    --group main:10198450176 \
    --sparse \
    --output "${OUTPUT_SUPER}" \
    --partition vendor:readonly:$(stat -c%s "${IMG}/vendor.img"):main --image vendor="${IMG}/vendor.img" \
    --partition system:readonly:$(stat -c%s "${IMG}/system.img"):main --image system="${IMG}/system.img" \
    --partition system_ext:readonly:$(stat -c%s "${IMG}/system_ext.img"):main --image system_ext="${IMG}/system_ext.img" \
    --partition product:readonly:$(stat -c%s "${IMG}/product.img"):main --image product="${IMG}/product.img" \
    --partition odm:readonly:$(stat -c%s "${IMG}/odm.img"):main --image odm="${IMG}/odm.img" \
    --partition my_product:readonly:$(stat -c%s "${IMG}/my_product.img"):main --image my_product="${IMG}/my_product.img" \
    --partition my_stock:readonly:$(stat -c%s "${IMG}/my_stock.img"):main --image my_stock="${IMG}/my_stock.img" \
    --partition my_manifest:readonly:$(stat -c%s "${IMG}/my_manifest.img"):main --image my_manifest="${IMG}/my_manifest.img" \
    --partition my_carrier:readonly:$(stat -c%s "${IMG}/my_carrier.img"):main --image my_carrier="${IMG}/my_carrier.img" \
    --partition my_region:readonly:$(stat -c%s "${IMG}/my_region.img"):main --image my_region="${IMG}/my_region.img" \
    --partition my_engineering:readonly:$(stat -c%s "${MY_ENGINEERING}"):main --image my_engineering="${MY_ENGINEERING}" \
    --partition my_company:readonly:$(stat -c%s "${MY_COMPANY}"):main --image my_company="${MY_COMPANY}" \
    --partition my_heytap:readonly:$(stat -c%s "${IMG}/my_heytap.img"):main --image my_heytap="${IMG}/my_heytap.img" \
    --partition my_preload:readonly:$(stat -c%s "${IMG}/my_preload.img"):main --image my_preload="${IMG}/my_preload.img" \
    --partition my_bigball:readonly:$(stat -c%s "${IMG}/my_bigball.img"):main --image my_bigball="${IMG}/my_bigball.img"

echo "[+] Done! Monolithic super_final.img generated successfully:"
ls -lh "${OUTPUT_SUPER}"
