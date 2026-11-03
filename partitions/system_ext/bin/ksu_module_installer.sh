#!/system/bin/sh
# KernelSU auto-installer for pre-staged modules

KSUD="/data/adb/ksud"
[ -f /system/bin/ksud ] && KSUD="/system/bin/ksud"
[ -f /system_ext/bin/ksud ] && KSUD="/system_ext/bin/ksud"

# If ksud is available, use official ksud module install
if [ -x "$KSUD" ] || which ksud >/dev/null 2>&1; then
    [ -z "$KSUD" ] || [ ! -x "$KSUD" ] && KSUD="ksud"
    if [ ! -d "/data/adb/modules/hybrid_mount" ] && [ -f "/system_ext/etc/ksu/Hybrid-Mount.zip" ]; then
        $KSUD module install /system_ext/etc/ksu/Hybrid-Mount.zip
    fi
    if [ ! -d "/data/adb/modules/zygisksu" ] && [ -f "/system_ext/etc/ksu/NeoZygisk.zip" ]; then
        $KSUD module install /system_ext/etc/ksu/NeoZygisk.zip
    fi
fi
