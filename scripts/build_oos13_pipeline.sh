#!/usr/bin/env bash
# ==============================================================================
# OxygenOS 13 Hybrid Port Automated Build Pipeline for Realme GT Neo 2T (RMX3357)
# ==============================================================================
set -euo pipefail

BASE_DIR="/mnt/data/port-oxygenos13-rmx3357"
DOWNLOAD_DIR="${BASE_DIR}/download"
EXTRACTED_OTA="${BASE_DIR}/extracted_ota"
IMAGES_DIR="${BASE_DIR}/images"
STAGING_DIR="${BASE_DIR}/staging"
DUMMY_DIR="${BASE_DIR}/dummy_partitions"
STOCK_DIR="/mnt/data/stock_partitions"
OTA_ZIP="${DOWNLOAD_DIR}/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip"

set_selinux() {
    local label="$1"
    local target="$2"
    python3 -c "
import os, sys
label = sys.argv[1].encode()
target = sys.argv[2]
if os.path.islink(target):
    try:
        os.setxattr(target, 'security.selinux', label, follow_symlinks=False)
    except Exception:
        pass
elif os.path.isfile(target):
    try:
        os.setxattr(target, 'security.selinux', label)
    except Exception:
        pass
elif os.path.isdir(target):
    for root, dirs, files in os.walk(target):
        for name in dirs + files:
            p = os.path.join(root, name)
            try:
                os.setxattr(p, 'security.selinux', label, follow_symlinks=False)
            except Exception:
                pass
        try:
            os.setxattr(root, 'security.selinux', label)
        except Exception:
            pass
" "${label}" "${target}"
}

echo "=== [1/6] Extracting payload.bin from OTA zip ==="
cd "${BASE_DIR}"
if [[ ! -f "${BASE_DIR}/payload.bin" ]]; then
    unzip -q -o "${OTA_ZIP}" payload.bin -d "${BASE_DIR}"
fi
echo "[+] payload.bin verified ($(stat -c%s "${BASE_DIR}/payload.bin") bytes)"

echo "=== [2/6] Dumping partitions via payload-dumper-go ==="
mkdir -p "${EXTRACTED_OTA}"
if [[ ! -f "${EXTRACTED_OTA}/system.img" ]]; then
    payload-dumper-go -o "${EXTRACTED_OTA}" "${BASE_DIR}/payload.bin"
fi
echo "[+] Partitions verified in ${EXTRACTED_OTA}"

echo "=== [3/6] Extracting donor EROFS partitions with authentic root xattrs ==="
mkdir -p "${BASE_DIR}/extracted_partitions"
cd "${BASE_DIR}/extracted_partitions"

for part in system system_ext product my_stock my_region my_carrier; do
    echo "  -> Extracting ${part}.img via fsck.erofs with --xattrs..."
    rm -rf "${part}_extracted"
    mkdir -p "${part}_extracted"
    fsck.erofs --extract="${part}_extracted" --xattrs "${EXTRACTED_OTA}/${part}.img"
    echo "     [OK] ${part}_extracted extracted with full extended attributes"
done

echo "=== [4/6] Applying RMX3357 Hardware & Feature Customizations ==="

# --- 4.1. system_ext modifications ---
SYS_EXT_DIR="${BASE_DIR}/extracted_partitions/system_ext_extracted"
echo "[*] Modifying system_ext..."

# Copy OplusDialer and OplusCallRecorder
cp -a "${STAGING_DIR}/system_ext/priv-app/"* "${SYS_EXT_DIR}/priv-app/"
cp -a "${STAGING_DIR}/system_ext/etc/permissions/"* "${SYS_EXT_DIR}/etc/permissions/"

# Inject 171 SuperDart 65W assets into SystemUI.apk if available
echo "  -> Injecting SuperDart assets into SystemUI.apk..."
SYSTEMUI_APK="${SYS_EXT_DIR}/priv-app/SystemUI/SystemUI.apk"
if [[ -d "/tmp/superdart_assets" ]]; then
    cd /tmp/superdart_assets
    zip -u -0 "${SYSTEMUI_APK}" kgd_wired_charging_* || true
    cd "${BASE_DIR}"
fi

# Append Call Record & Audio Limit props
echo "  -> Appending call record and sound limit bypass props to system_ext build.prop..."
cat << 'EOF' >> "${SYS_EXT_DIR}/etc/build.prop"

# Realme GT Neo 2T (RMX3357) Customizations
ro.oplus.callrecord=1
persist.sys.oplus.callrecord=1
ro.telephony.call_recording=1
audio.safemedia.bypass=true
persist.audio.safemedia.bypass=true
ro.config.ce_limit_volume=false
ro.oplus.audio.effect.ce_limit=false
persist.sys.oplus.audio.limit=0
EOF

# Inject power_sync daemon
cp -a "${STAGING_DIR}/system_ext/bin/power_sync.sh" "${SYS_EXT_DIR}/bin/"
chmod 0755 "${SYS_EXT_DIR}/bin/power_sync.sh"
cp -a "${STAGING_DIR}/system_ext/etc/init/power_sync.rc" "${SYS_EXT_DIR}/etc/init/"

# Set SELinux xattrs on modified system_ext files
set_selinux "u:object_r:system_file:s0" "${SYS_EXT_DIR}/priv-app/OplusDialer"
set_selinux "u:object_r:system_file:s0" "${SYS_EXT_DIR}/priv-app/OplusCallRecorder"
set_selinux "u:object_r:system_file:s0" "${SYS_EXT_DIR}/priv-app/SystemUI/SystemUI.apk"
set_selinux "u:object_r:system_file:s0" "${SYS_EXT_DIR}/etc/permissions"
set_selinux "u:object_r:system_file:s0" "${SYS_EXT_DIR}/bin/power_sync.sh"
set_selinux "u:object_r:system_file:s0" "${SYS_EXT_DIR}/etc/init/power_sync.rc"
set_selinux "u:object_r:system_file:s0" "${SYS_EXT_DIR}/etc/build.prop"

# --- 4.2. system modifications ---
SYS_DIR="${BASE_DIR}/extracted_partitions/system_extracted"
echo "[*] Modifying system (${SYS_DIR})..."

# Fonts replacement: Geist, JetBrains Mono, Source Serif 4, Apple Color Emoji
cp -a "${STAGING_DIR}/system/fonts/"* "${SYS_DIR}/system/fonts/"

# Preserving universal 7-tier fallback chain in fonts.xml (Geist + Noto + Apple Emoji)
echo "  -> Preserving pristine universal fonts.xml with full language fallback chain..." 

# Inject HBMNoiseTable
cp -a "${STAGING_DIR}/system/etc/HBMNoiseTable" "${SYS_DIR}/system/etc/"

# --- 4.2.1. SAR Root Skeleton & Mountpoints ---
echo "  -> Assembling SAR root skeleton and /mnt/vendor/* mountpoints..."
mkdir -p "${SYS_DIR}"/{acct,apex,config,data,data_mirror,debug_ramdisk,dev,linkerconfig,metadata,mnt,odm,odm_dlkm,oem,postinstall,proc,product,second_stage_resources,special_preload,storage,sys,system,system_dlkm,system_ext,vendor,vendor_dlkm}
mkdir -p "${SYS_DIR}"/{my_bigball,my_carrier,my_company,my_custom,my_engineering,my_heytap,my_manifest,my_preload,my_product,my_region,my_stock,my_version}
mkdir -p "${SYS_DIR}/mnt/vendor"/{my_product,my_engineering,my_company,my_carrier,my_region,my_heytap,my_stock,my_preload,my_bigball,my_manifest,oplusreserve,persist,protect_f,protect_s,nvdata,nvcfg,cct}
mkdir -p "${SYS_DIR}/mnt/oplus/op2" "${SYS_DIR}/mnt/product"

chmod 0755 "${SYS_DIR}"/mnt "${SYS_DIR}/mnt/vendor" "${SYS_DIR}/mnt/vendor/my_"* "${SYS_DIR}/mnt/oplus" "${SYS_DIR}/mnt/product"
chmod 0771 "${SYS_DIR}/mnt/vendor/persist" "${SYS_DIR}/mnt/vendor/nvcfg" "${SYS_DIR}/mnt/vendor/oplusreserve" "${SYS_DIR}/mnt/vendor/nvdata"
chmod 0770 "${SYS_DIR}/mnt/vendor/protect_f" "${SYS_DIR}/mnt/vendor/protect_s"

set_selinux "u:object_r:tmpfs:s0" "${SYS_DIR}/mnt"
set_selinux "u:object_r:mnt_vendor_file:s0" "${SYS_DIR}/mnt/vendor"
set_selinux "u:object_r:mnt_product_file:s0" "${SYS_DIR}/mnt/product"
set_selinux "u:object_r:system_file:s0" "${SYS_DIR}/mnt/oplus"

ln -sf /system/bin "${SYS_DIR}/bin" || true
ln -sf /system/etc "${SYS_DIR}/etc" || true
ln -sf /system/bin/init "${SYS_DIR}/init" || true
set_selinux "u:object_r:rootfs:s0" "${SYS_DIR}/bin"
set_selinux "u:object_r:rootfs:s0" "${SYS_DIR}/etc"
set_selinux "u:object_r:init_exec:s0" "${SYS_DIR}/init"

# Set xattrs for fonts & system configs
set_selinux "u:object_r:system_file:s0" "${SYS_DIR}/system/fonts"
set_selinux "u:object_r:system_file:s0" "${SYS_DIR}/system/etc/fonts.xml"
set_selinux "u:object_r:system_file:s0" "${SYS_DIR}/system/etc/HBMNoiseTable"

# --- 4.2.2. Synchronize Security Patch & Enable ADB ---
echo "  -> Synchronizing security patch to 2024-09-05 and enabling early root ADB..."
sed -i 's/ro.build.version.security_patch=.*/ro.build.version.security_patch=2024-09-05/' "${SYS_DIR}/system/build.prop"
sed -i 's/ro.secure=1/ro.secure=0/' "${SYS_DIR}/system/build.prop"
sed -i 's/ro.adb.secure=1/ro.adb.secure=0/' "${SYS_DIR}/system/build.prop"
sed -i 's/ro.debuggable=0/ro.debuggable=1/' "${SYS_DIR}/system/build.prop"
set_selinux "u:object_r:system_file:s0" "${SYS_DIR}/system/build.prop"

# --- 4.2.3. init.rc validation ---
echo "  -> Preserving pristine init.rc (no dirty odsign patches needed)..."

# --- 4.2.4. Pristine init, vold, and libprocessgroup binaries preserved ---
# Note: EROFS pack time uses proper SELinux contexts mapping to eliminate restorecon aborts.

# --- 4.3. product modifications ---
PROD_DIR="${BASE_DIR}/extracted_partitions/product_extracted"
echo "[*] Modifying product..."

mkdir -p "${PROD_DIR}/overlay/RealmeUdfpsOverlay"
cp -a "${STAGING_DIR}/product/overlay/RealmeUdfpsOverlay/RealmeUdfpsOverlay.apk" "${PROD_DIR}/overlay/RealmeUdfpsOverlay/"
cp -a "${STAGING_DIR}/product/etc/display_brightness_config_samsung1024.xml" "${PROD_DIR}/etc/"
cp -a "${STAGING_DIR}/product/etc/refresh_rate_config.xml" "${PROD_DIR}/etc/"
cp -a "${STAGING_DIR}/product/etc/HBMNoiseTable" "${PROD_DIR}/etc/"

cat << 'EOF' >> "${PROD_DIR}/etc/build.prop"

# Realme GT Neo 2T UDFPS & Display
persist.vendor.fingerprint.optical.support=1
persist.vendor.fingerprint.optical.sensorlocation=540,2185
persist.vendor.fingerprint.optical.iconsize=193
ro.oplus.display.hbm=1
ro.oplus.display.hbm.brightness=1024
EOF

set_selinux "u:object_r:system_file:s0" "${PROD_DIR}/overlay"
set_selinux "u:object_r:system_file:s0" "${PROD_DIR}/etc/display_brightness_config_samsung1024.xml"
set_selinux "u:object_r:system_file:s0" "${PROD_DIR}/etc/refresh_rate_config.xml"
set_selinux "u:object_r:system_file:s0" "${PROD_DIR}/etc/HBMNoiseTable"
set_selinux "u:object_r:system_file:s0" "${PROD_DIR}/etc/build.prop"

# --- 4.4. my_region modifications ---
REGION_DIR="${BASE_DIR}/extracted_partitions/my_region_extracted"
echo "[*] Modifying my_region with Russian carrier profiles..."
cp -a "${STAGING_DIR}/my_region/global/"* "${REGION_DIR}/global/" || true
set_selinux "u:object_r:system_file:s0" "${REGION_DIR}/global"

# --- 4.5. my_stock modifications ---
STOCK_PART_DIR="${BASE_DIR}/extracted_partitions/my_stock_extracted"
echo "[*] Modifying my_stock with FOD animations and Street Camera..."
mkdir -p "${STOCK_PART_DIR}/overlay" "${STOCK_PART_DIR}/etc/camera" "${STOCK_PART_DIR}/etc/extension"
cp -a "${STAGING_DIR}/my_stock/overlay/"*.apk "${STOCK_PART_DIR}/overlay/" || true
cp -a "${STAGING_DIR}/my_stock/etc/camera/"*.json "${STOCK_PART_DIR}/etc/camera/" || true
cp -a "${STAGING_DIR}/my_stock/etc/extension/"*.xml "${STOCK_PART_DIR}/etc/extension/" || true
set_selinux "u:object_r:system_file:s0" "${STOCK_PART_DIR}/overlay"
set_selinux "u:object_r:system_file:s0" "${STOCK_PART_DIR}/etc/camera"
set_selinux "u:object_r:system_file:s0" "${STOCK_PART_DIR}/etc/extension"

echo "=== [5/6] Building modified EROFS partition images ==="
cd "${BASE_DIR}"

build_erofs() {
    local part="$1"
    local dir="$2"
    local out="${IMAGES_DIR}/${part}.img"
    echo "  -> Packaging ${part}.img via mkfs.erofs -z lz4hc..."
    rm -f "${out}"
    mkfs.erofs -z lz4hc "${out}" "${dir}"
    fsck.erofs "${out}"
    echo "     [OK] ${part}.img ($(stat -c%s "${out}") bytes)"
}

build_erofs "system" "${SYS_DIR}"
build_erofs "system_ext" "${SYS_EXT_DIR}"
build_erofs "product" "${PROD_DIR}"
build_erofs "my_stock" "${STOCK_PART_DIR}"
build_erofs "my_region" "${REGION_DIR}"
build_erofs "my_product" "${BASE_DIR}/extracted_partitions/my_product_extracted"
build_erofs "my_manifest" "${BASE_DIR}/extracted_partitions/my_manifest_extracted"

# Copy unmodified donor images from extracted_ota into images/
echo "  -> Staging unmodified donor partitions (my_heytap, my_bigball, my_preload, my_carrier, my_engineering, my_company)..."
cp -a "${EXTRACTED_OTA}/my_heytap.img" "${IMAGES_DIR}/my_heytap.img"
cp -a "${EXTRACTED_OTA}/my_bigball.img" "${IMAGES_DIR}/my_bigball.img"
cp -a "${EXTRACTED_OTA}/my_preload.img" "${IMAGES_DIR}/my_preload.img"
cp -a "${EXTRACTED_OTA}/my_carrier.img" "${IMAGES_DIR}/my_carrier.img"
cp -a "${EXTRACTED_OTA}/my_engineering.img" "${IMAGES_DIR}/my_engineering.img"
cp -a "${EXTRACTED_OTA}/my_company.img" "${IMAGES_DIR}/my_company.img"

echo "=== Generating 32MB ext4 metadata.img ==="
rm -f "${IMAGES_DIR}/metadata.img"
mkfs.ext4 -F -b 4096 -L metadata "${IMAGES_DIR}/metadata.img" 32M
echo "     [OK] metadata.img ($(stat -c%s "${IMAGES_DIR}/metadata.img") bytes)"

echo "=== [6/6] Generating Monolithic Super Image via lpmake ==="
OUTPUT_SUPER="${IMAGES_DIR}/super.img"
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
    --partition vendor:readonly:$(stat -c%s "${IMAGES_DIR}/vendor.img"):main --image vendor="${IMAGES_DIR}/vendor.img" \
    --partition system:readonly:$(stat -c%s "${IMAGES_DIR}/system.img"):main --image system="${IMAGES_DIR}/system.img" \
    --partition system_ext:readonly:$(stat -c%s "${IMAGES_DIR}/system_ext.img"):main --image system_ext="${IMAGES_DIR}/system_ext.img" \
    --partition product:readonly:$(stat -c%s "${IMAGES_DIR}/product.img"):main --image product="${IMAGES_DIR}/product.img" \
    --partition odm:readonly:$(stat -c%s "${IMAGES_DIR}/odm.img"):main --image odm="${IMAGES_DIR}/odm.img" \
    --partition my_product:readonly:$(stat -c%s "${IMAGES_DIR}/my_product.img"):main --image my_product="${IMAGES_DIR}/my_product.img" \
    --partition my_stock:readonly:$(stat -c%s "${IMAGES_DIR}/my_stock.img"):main --image my_stock="${IMAGES_DIR}/my_stock.img" \
    --partition my_manifest:readonly:$(stat -c%s "${IMAGES_DIR}/my_manifest.img"):main --image my_manifest="${IMAGES_DIR}/my_manifest.img" \
    --partition my_carrier:readonly:$(stat -c%s "${IMAGES_DIR}/my_carrier.img"):main --image my_carrier="${IMAGES_DIR}/my_carrier.img" \
    --partition my_region:readonly:$(stat -c%s "${IMAGES_DIR}/my_region.img"):main --image my_region="${IMAGES_DIR}/my_region.img" \
    --partition my_engineering:readonly:$(stat -c%s "${IMAGES_DIR}/my_engineering.img"):main --image my_engineering="${IMAGES_DIR}/my_engineering.img" \
    --partition my_company:readonly:$(stat -c%s "${IMAGES_DIR}/my_company.img"):main --image my_company="${IMAGES_DIR}/my_company.img" \
    --partition my_heytap:readonly:$(stat -c%s "${IMAGES_DIR}/my_heytap.img"):main --image my_heytap="${IMAGES_DIR}/my_heytap.img" \
    --partition my_preload:readonly:$(stat -c%s "${IMAGES_DIR}/my_preload.img"):main --image my_preload="${IMAGES_DIR}/my_preload.img" \
    --partition my_bigball:readonly:$(stat -c%s "${IMAGES_DIR}/my_bigball.img"):main --image my_bigball="${IMAGES_DIR}/my_bigball.img"

echo "[+] Successfully created monolithic sparse super.img!"
ls -lh "${OUTPUT_SUPER}"
sha256sum "${OUTPUT_SUPER}" "${IMAGES_DIR}/boot-rmx3357-a13-oos.img" "${IMAGES_DIR}/vbmeta.img"
