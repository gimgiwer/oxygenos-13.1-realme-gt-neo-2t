#!/usr/bin/env bash
set -euo pipefail

APK_TOOL_DIR="/home/gimgiwer/Android/Sdk/build-tools/35.0.0"
KEYSTORE="/home/gimgiwer/.android/debug.keystore"

sign_apk() {
    local apk="$1"
    echo "==> Processing: ${apk}"
    
    if [ ! -f "${apk}" ]; then
        echo "Error: ${apk} not found!"
        return 1
    fi

    # Strip existing invalid/stripped META-INF
    zip -d "${apk}" "META-INF/*" 2>/dev/null || true

    # Zipalign 4-byte
    local aligned="${apk}.aligned"
    rm -f "${aligned}"
    "${APK_TOOL_DIR}/zipalign" -p -f 4 "${apk}" "${aligned}"

    # Sign with v1, v2, v3
    "${APK_TOOL_DIR}/apksigner" sign \
        --ks "${KEYSTORE}" \
        --ks-pass pass:android \
        --key-pass pass:android \
        --ks-key-alias androiddebugkey \
        --v1-signing-enabled true \
        --v2-signing-enabled true \
        --v3-signing-enabled true \
        "${aligned}"

    # Verify signature
    "${APK_TOOL_DIR}/apksigner" verify "${aligned}"
    echo "[+] Verified: ${apk}"

    # Replace original
    mv "${aligned}" "${apk}"
    chmod 0644 "${apk}"
}

EXT="/mnt/data/port-oxygenos13-rmx3357/extracted_partitions"

sign_apk "${EXT}/my_bigball_extracted/priv-app/InCallUI/InCallUI.apk"
sign_apk "${EXT}/my_bigball_extracted/priv-app/OppoGallery2/OppoGallery2.apk"
sign_apk "${EXT}/system_ext_extracted/priv-app/Settings/Settings.apk"
sign_apk "${EXT}/system_ext_extracted/priv-app/SystemUI/SystemUI.apk"

echo "[SUCCESS] All target APKs signed and verified!"
