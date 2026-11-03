#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Build & Sign Cyrillic T9 RRO Overlay for com.android.contacts
# Device: Realme GT Neo 2T (RMX3357) / OxygenOS 13.1
# ==============================================================================

SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-/home/gimgiwer/Android/Sdk}}"
AAPT2="${AAPT2:-${SDK_ROOT}/build-tools/35.0.0/aapt2}"
ZIPALIGN="${ZIPALIGN:-${SDK_ROOT}/build-tools/35.0.0/zipalign}"
APKSIGNER="${APKSIGNER:-${SDK_ROOT}/build-tools/35.0.0/apksigner}"
ANDROID_JAR="${ANDROID_JAR:-${SDK_ROOT}/platforms/android-34/android.jar}"
KEYSTORE="${KEYSTORE:-/home/gimgiwer/.android/debug.keystore}"

BASE_DIR="/mnt/data/port-oxygenos13-rmx3357"
OVERLAY_SRC_DIR="${BASE_DIR}/port-git-diff/staging/overlay_contacts_ru"
BUILD_DIR="${BASE_DIR}/build_tmp/overlay_contacts_ru"
OUTPUT_DIR="${BASE_DIR}/extracted_partitions/my_bigball_extracted/overlay/OplusContactsOverlayRu"

# Ensure clean teardown on exit or failure
trap 'rm -rf "${BUILD_DIR}"' EXIT

echo "[*] Setting up overlay build workspace..."
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}" "${OUTPUT_DIR}"

if [[ ! -d "${OVERLAY_SRC_DIR}" ]]; then
    echo "[-] Error: Overlay source directory ${OVERLAY_SRC_DIR} not found!" >&2
    exit 1
fi

# Copy tracked source files into ephemeral build dir
cp -r "${OVERLAY_SRC_DIR}/"* "${BUILD_DIR}/"

# 1. Compile resources
echo "[*] Compiling resources with aapt2..."
"${AAPT2}" compile --dir "${BUILD_DIR}/res" -o "${BUILD_DIR}/compiled_res.zip"

# 2. Link APK with min/target SDK explicitly set
echo "[*] Linking overlay APK..."
"${AAPT2}" link -I "${ANDROID_JAR}" \
    --min-sdk-version 33 \
    --target-sdk-version 33 \
    --version-code 1 \
    --version-name "1.0" \
    --manifest "${BUILD_DIR}/AndroidManifest.xml" \
    -o "${BUILD_DIR}/overlay_unsigned.apk" \
    "${BUILD_DIR}/compiled_res.zip"

# 3. Zipalign
echo "[*] Zipaligning APK..."
"${ZIPALIGN}" -p -f 4 "${BUILD_DIR}/overlay_unsigned.apk" "${BUILD_DIR}/overlay_aligned.apk"

# 4. Sign APK
echo "[*] Signing APK with debug keystore..."
"${APKSIGNER}" sign \
    --ks "${KEYSTORE}" \
    --ks-pass pass:android \
    --key-pass pass:android \
    --ks-key-alias androiddebugkey \
    --v1-signing-enabled true \
    --v2-signing-enabled true \
    --v3-signing-enabled true \
    "${BUILD_DIR}/overlay_aligned.apk"

# 5. Verify signature
"${APKSIGNER}" verify "${BUILD_DIR}/overlay_aligned.apk"

# 6. Deploy to extracted_partitions
cp -a "${BUILD_DIR}/overlay_aligned.apk" "${OUTPUT_DIR}/OplusContactsOverlayRu.apk"
chmod 0644 "${OUTPUT_DIR}/OplusContactsOverlayRu.apk"
setfattr -n security.selinux -v "u:object_r:system_file:s0" "${OUTPUT_DIR}" 2>/dev/null || true
setfattr -n security.selinux -v "u:object_r:system_file:s0" "${OUTPUT_DIR}/OplusContactsOverlayRu.apk" 2>/dev/null || true

echo "[+] Successfully generated and deployed: ${OUTPUT_DIR}/OplusContactsOverlayRu.apk"
