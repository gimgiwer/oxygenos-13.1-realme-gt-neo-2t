#!/usr/bin/env bash
set -euo pipefail

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?Set ANDROID_HOME to the Android SDK path}}"
BUILD_TOOLS="${SDK}/build-tools/35.0.0"
PLATFORM="${SDK}/platforms/android-34/android.jar"
MOD_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
XSTUBS="${XPOSED_API_JAR:?Set XPOSED_API_JAR to an Xposed API stub jar}"
WORK_DIR=$(mktemp -d)
trap 'rm -rf -- "${WORK_DIR:?}"' EXIT
mkdir -p "${WORK_DIR}/classes" "${WORK_DIR}/dex"

echo "=== [2/7] Compiling Android resources with aapt2 ==="
"${BUILD_TOOLS}/aapt2" compile --dir "${MOD_DIR}/res" -o "${WORK_DIR}/res.zip"

echo "=== [3/7] Linking package with aapt2 ==="
"${BUILD_TOOLS}/aapt2" link \
    -I "${PLATFORM}" \
    --manifest "${MOD_DIR}/AndroidManifest.xml" \
    --java "${WORK_DIR}/gen" \
    -o "${WORK_DIR}/unaligned.apk" \
    "${WORK_DIR}/res.zip"

echo "=== [4/7] Compiling Java classes with javac ==="
javac -source 17 -target 17 \
    -cp "${PLATFORM}:${XSTUBS}" \
    -d "${WORK_DIR}/classes" \
    "${MOD_DIR}/src/com/oplus/hook/fontredirection/FontHookEntry.java"

echo "=== [5/7] Converting bytecode to classes.dex with d8 ==="
(cd "${WORK_DIR}/classes" && jar cf "${WORK_DIR}/classes.jar" .)
"${BUILD_TOOLS}/d8" "${WORK_DIR}/classes.jar" \
    --output "${WORK_DIR}/dex"

echo "=== [6/7] Packaging classes.dex and assets into APK ==="
cp "${WORK_DIR}/dex/classes.dex" "${WORK_DIR}/"
(cd "${WORK_DIR}" && zip -uj "${WORK_DIR}/unaligned.apk" classes.dex)
(cd "${MOD_DIR}" && zip -r "${WORK_DIR}/unaligned.apk" assets)

echo "=== [7/7] Zipaligning and Signing APK ==="
"${BUILD_TOOLS}/zipalign" -f 4 "${WORK_DIR}/unaligned.apk" "${WORK_DIR}/aligned.apk"

"${BUILD_TOOLS}/apksigner" sign \
    --ks "${APK_KEYSTORE:?Set APK_KEYSTORE to your signing key}" \
    --out "${MOD_DIR}/FontRedirectionHook.apk" \
    "${WORK_DIR}/aligned.apk"

echo "[+] Build complete! Output APK: ${MOD_DIR}/FontRedirectionHook.apk"
"${BUILD_TOOLS}/apksigner" verify -v "${MOD_DIR}/FontRedirectionHook.apk"
ls -lh "${MOD_DIR}/FontRedirectionHook.apk"
