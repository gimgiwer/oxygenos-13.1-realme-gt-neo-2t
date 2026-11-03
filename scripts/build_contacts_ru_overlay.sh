#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Build & Sign Cyrillic T9 RRO Overlay for com.android.contacts
# Device: Realme GT Neo 2T (RMX3357) / OxygenOS 13.1
# ==============================================================================

AAPT2="/home/gimgiwer/Android/Sdk/build-tools/35.0.0/aapt2"
ZIPALIGN="/home/gimgiwer/Android/Sdk/build-tools/35.0.0/zipalign"
APKSIGNER="/home/gimgiwer/Android/Sdk/build-tools/35.0.0/apksigner"
ANDROID_JAR="/home/gimgiwer/Android/Sdk/platforms/android-34/android.jar"
KEYSTORE="/home/gimgiwer/.android/debug.keystore"

BASE_DIR="/mnt/data/port-oxygenos13-rmx3357"
OVERLAY_SRC_DIR="${BASE_DIR}/port-git-diff/staging/overlay_contacts_ru"
BUILD_DIR="${BASE_DIR}/build_tmp/overlay_contacts_ru"
OUTPUT_DIR="${BASE_DIR}/extracted_partitions/my_bigball_extracted/overlay/OplusContactsOverlayRu"

echo "[*] Setting up overlay build workspace..."
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}/res/values" "${BUILD_DIR}/res/values-ru" "${OUTPUT_DIR}"

# 1. AndroidManifest.xml
cat << 'EOF' > "${BUILD_DIR}/AndroidManifest.xml"
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="com.oplus.contacts.overlay.ru">
    <overlay
        android:targetPackage="com.android.contacts"
        android:isStatic="true"
        android:priority="1000"/>
    <application android:hasCode="false"/>
</manifest>
EOF

# 2. Cyrillic T9 Letter Arrays (default values + values-ru)
cat << 'EOF' > "${BUILD_DIR}/res/values/arrays.xml"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <array name="dialpad_letters">
        <item />
        <item>ABC\nАБВГ</item>
        <item>DEF\nДЕЁЖЗ</item>
        <item>GHI\nИЙКЛ</item>
        <item>JKL\nМНОП</item>
        <item>MNO\nРСТУ</item>
        <item>PQRS\nФХЦЧ</item>
        <item>TUV\nШЩЪЫ</item>
        <item>WXYZ\nЬЭЮЯ</item>
        <item />
        <item>+</item>
        <item />
    </array>
    <array name="talkback_dialpad_letters">
        <item />
        <item>ABC, АБВГ</item>
        <item>DEF, ДЕЁЖЗ</item>
        <item>GHI, ИЙКЛ</item>
        <item>JKL, МНОП</item>
        <item>MNO, РСТУ</item>
        <item>PQRS, ФХЦЧ</item>
        <item>TUV, ШЩЪЫ</item>
        <item>WXYZ, ЬЭЮЯ</item>
        <item />
        <item>+</item>
        <item />
    </array>
</resources>
EOF

cp "${BUILD_DIR}/res/values/arrays.xml" "${BUILD_DIR}/res/values-ru/arrays.xml"

# 3. Compile resources
echo "[*] Compiling resources with aapt2..."
"${AAPT2}" compile --dir "${BUILD_DIR}/res" -o "${BUILD_DIR}/compiled_res.zip"

# 4. Link APK
echo "[*] Linking overlay APK..."
"${AAPT2}" link -I "${ANDROID_JAR}" \
    --manifest "${BUILD_DIR}/AndroidManifest.xml" \
    -o "${BUILD_DIR}/overlay_unsigned.apk" \
    "${BUILD_DIR}/compiled_res.zip"

# 5. Zipalign
echo "[*] Zipaligning APK..."
"${ZIPALIGN}" -p -f 4 "${BUILD_DIR}/overlay_unsigned.apk" "${BUILD_DIR}/overlay_aligned.apk"

# 6. Sign APK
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

# 7. Verify signature
"${APKSIGNER}" verify "${BUILD_DIR}/overlay_aligned.apk"

# 8. Deploy to extracted_partitions
cp -a "${BUILD_DIR}/overlay_aligned.apk" "${OUTPUT_DIR}/OplusContactsOverlayRu.apk"
chmod 0644 "${OUTPUT_DIR}/OplusContactsOverlayRu.apk"
setfattr -n security.selinux -v "u:object_r:system_file:s0" "${OUTPUT_DIR}" 2>/dev/null || true
setfattr -n security.selinux -v "u:object_r:system_file:s0" "${OUTPUT_DIR}/OplusContactsOverlayRu.apk" 2>/dev/null || true

echo "[+] Successfully generated and deployed: ${OUTPUT_DIR}/OplusContactsOverlayRu.apk"
rm -rf "${BUILD_DIR}"
