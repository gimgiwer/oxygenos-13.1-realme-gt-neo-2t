#!/usr/bin/env bash
set -euo pipefail

BASE="/mnt/data/port-oxygenos13-rmx3357"
IMG="${BASE}/images"
EXT="${BASE}/extracted_partitions"

echo "=== Repacking my_manifest.img ==="
rm -f "${IMG}/my_manifest.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_manifest.img" "${EXT}/my_manifest_extracted"
fsck.erofs "${IMG}/my_manifest.img"

echo "=== Repacking my_stock.img ==="
rm -f "${IMG}/my_stock.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_stock.img" "${EXT}/my_stock_extracted"
fsck.erofs "${IMG}/my_stock.img"

echo "=== Repacking my_bigball.img ==="
rm -f "${IMG}/my_bigball.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_bigball.img" "${EXT}/my_bigball_extracted"
fsck.erofs "${IMG}/my_bigball.img"

echo "=== Repacking my_product.img ==="
rm -f "${IMG}/my_product.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_product.img" "${EXT}/my_product_extracted"
fsck.erofs "${IMG}/my_product.img"

echo "=== Repacking my_region.img ==="
rm -f "${IMG}/my_region.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_region.img" "${EXT}/my_region_extracted"
fsck.erofs "${IMG}/my_region.img"

echo "=== Repacking product.img ==="
rm -f "${IMG}/product.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/product.img" "${EXT}/product_extracted"
fsck.erofs "${IMG}/product.img"

echo "=== Repacking system.img ==="
rm -f "${IMG}/system.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/system.img" "${EXT}/system_extracted"
fsck.erofs "${IMG}/system.img"

echo "=== Repacking system_ext.img ==="
rm -f "${IMG}/system_ext.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/system_ext.img" "${EXT}/system_ext_extracted"
fsck.erofs "${IMG}/system_ext.img"

echo "=== Repacking my_heytap.img ==="
rm -f "${IMG}/my_heytap.img"
mkfs.erofs --all-root -z lz4hc "${IMG}/my_heytap.img" "${EXT}/my_heytap_extracted"
fsck.erofs "${IMG}/my_heytap.img"

echo "=== Generating Monolithic Super Image via build_super_final.sh ==="
bash "${BASE}/port-git-diff/scripts/build_super_final.sh"

echo "=== Repack and Super build completed successfully! ==="
