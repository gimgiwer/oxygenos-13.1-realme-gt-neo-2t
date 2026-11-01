#!/usr/bin/env bash
set -euo pipefail

BASE="/mnt/data/port-oxygenos13-rmx3357"
IMG="${BASE}/images"
OUTPUT_SUPER="${IMG}/super_final.img"

echo "=== Generating Monolithic Super Image: ${OUTPUT_SUPER} ==="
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
    --partition my_engineering:readonly:$(stat -c%s "${BASE}/extracted_ota/my_engineering.img"):main --image my_engineering="${BASE}/extracted_ota/my_engineering.img" \
    --partition my_company:readonly:$(stat -c%s "${BASE}/extracted_ota/my_company.img"):main --image my_company="${BASE}/extracted_ota/my_company.img" \
    --partition my_heytap:readonly:$(stat -c%s "${IMG}/my_heytap.img"):main --image my_heytap="${IMG}/my_heytap.img" \
    --partition my_preload:readonly:$(stat -c%s "${IMG}/my_preload.img"):main --image my_preload="${IMG}/my_preload.img" \
    --partition my_bigball:readonly:$(stat -c%s "${IMG}/my_bigball.img"):main --image my_bigball="${IMG}/my_bigball.img"

echo "[+] Done! Monolithic super_final.img generated successfully:"
ls -lh "${OUTPUT_SUPER}"
