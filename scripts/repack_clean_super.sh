#!/usr/bin/env bash
set -euo pipefail

BASE="/mnt/data/port-oxygenos13-rmx3357"
IMG="${BASE}/images"
EXT="${BASE}/extracted_partitions"

echo "=== [1/7] Packaging my_manifest.img ==="
rm -f "${IMG}/my_manifest.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_manifest.img" "${EXT}/my_manifest_extracted"
fsck.erofs "${IMG}/my_manifest.img"

echo "=== [2/7] Packaging my_product.img (clean: no Sogou, no Amap) ==="
rm -f "${IMG}/my_product.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_product.img" "${EXT}/my_product_extracted"
fsck.erofs "${IMG}/my_product.img"

echo "=== [3/7] Packaging my_region.img (unlocked 5G/VoLTE/VoWiFi/APN/RAT) ==="
rm -f "${IMG}/my_region.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_region.img" "${EXT}/my_region_extracted"
fsck.erofs "${IMG}/my_region.img"

echo "=== [4/7] Packaging my_stock.img (clean: no OPForum) ==="
rm -f "${IMG}/my_stock.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_stock.img" "${EXT}/my_stock_extracted"
fsck.erofs "${IMG}/my_stock.img"

echo "=== [5/7] Packaging my_preload.img (clean: no TikTok, no Netflix) ==="
rm -f "${IMG}/my_preload.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_preload.img" "${EXT}/my_preload_extracted"
fsck.erofs "${IMG}/my_preload.img"

echo "=== [6/7] Packaging my_bigball.img (clean: no bloat, clean workspace) ==="
rm -f "${IMG}/my_bigball.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_bigball.img" "${EXT}/my_bigball_extracted"
fsck.erofs "${IMG}/my_bigball.img"

echo "=== Packaging my_heytap.img (clean: Chromium v157 standalone) ==="
rm -f "${IMG}/my_heytap.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_heytap.img" "${EXT}/my_heytap_extracted"
fsck.erofs "${IMG}/my_heytap.img"

echo "=== Packaging product.img ==="
rm -f "${IMG}/product.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/product.img" "${EXT}/product_extracted"
fsck.erofs "${IMG}/product.img"

echo "=== [7/8] Packaging system.img (with permanent vold patch) ==="
rm -f "${IMG}/system.img"
mkfs.erofs -z lz4hc "${IMG}/system.img" "${EXT}/system_extracted"
fsck.erofs "${IMG}/system.img"

echo "=== [8/8] Packaging system_ext.img (with monochromatic clock patch, no red 1) ==="
rm -f "${IMG}/system_ext.img"
mkfs.erofs -z lz4hc "${IMG}/system_ext.img" "${EXT}/system_ext_extracted"
fsck.erofs "${IMG}/system_ext.img"

echo "=== Generating Monolithic Super Image via lpmake ==="
OUTPUT_SUPER="${IMG}/super_new.img"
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

echo "[+] Successfully created monolithic sparse super.img!"
ls -lh "${OUTPUT_SUPER}"
sha256sum "${OUTPUT_SUPER}"
