#!/usr/bin/env bash
set -euo pipefail

SDK_DIR="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?Set ANDROID_HOME to the Android SDK path}}"
BUILD_TOOLS="${SDK_DIR}/build-tools/35.0.0"
PLATFORM_JAR="${SDK_DIR}/platforms/android-34/android.jar"
AAPT2="${BUILD_TOOLS}/aapt2"
D8="${BUILD_TOOLS}/d8"
ZIPALIGN="${BUILD_TOOLS}/zipalign"
APKSIGNER="${BUILD_TOOLS}/apksigner"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR=$(mktemp -d)
trap 'rm -rf -- "${WORK_DIR:?}"' EXIT
OUT_DIR="${SCRIPT_DIR}/out"
KEYSTORE="${APK_KEYSTORE:?Set APK_KEYSTORE to your signing key}"

mkdir -p "${WORK_DIR}/compiled" "${WORK_DIR}/gen" "${WORK_DIR}/obj" "${WORK_DIR}/bin" "${OUT_DIR}"

"${AAPT2}" compile --dir "${SCRIPT_DIR}/res" -o "${WORK_DIR}/compiled/resources.zip"

"${AAPT2}" link \
    -I "${PLATFORM_JAR}" \
    --manifest "${SCRIPT_DIR}/AndroidManifest.xml" \
    --java "${WORK_DIR}/gen" \
    -o "${WORK_DIR}/base.apk" \
    "${WORK_DIR}/compiled/resources.zip" \
    --auto-add-overlay

javac -encoding UTF-8 \
    -source 11 -target 11 \
    -cp "${PLATFORM_JAR}:${WORK_DIR}/gen" \
    -d "${WORK_DIR}/obj" \
    "${SCRIPT_DIR}/src/com/neocore/bypasscharge/BypassTileService.java" \
    "${WORK_DIR}/gen/com/neocore/bypasscharge/R.java"

(cd "${WORK_DIR}/obj" && jar cf "${WORK_DIR}/classes.jar" .)
"${D8}" \
    --lib "${PLATFORM_JAR}" \
    --min-api 24 \
    --output "${WORK_DIR}/bin/" \
    "${WORK_DIR}/classes.jar"

cp "${WORK_DIR}/base.apk" "${WORK_DIR}/unaligned.apk"
zip -j "${WORK_DIR}/unaligned.apk" "${WORK_DIR}/bin/classes.dex"
"${ZIPALIGN}" -f -p 4 "${WORK_DIR}/unaligned.apk" "${WORK_DIR}/aligned.apk"

"${APKSIGNER}" sign \
    --ks "${KEYSTORE}" \
    --out "${OUT_DIR}/BypassChargeTile.apk" \
    "${WORK_DIR}/aligned.apk"

"${APKSIGNER}" verify "${OUT_DIR}/BypassChargeTile.apk"
echo "Built ${OUT_DIR}/BypassChargeTile.apk"
