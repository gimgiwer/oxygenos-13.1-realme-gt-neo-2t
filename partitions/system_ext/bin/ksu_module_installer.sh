#!/system/bin/sh
# ============================================================================
# KernelSU Next 2-Stage Zero-Soft-Reboot Module Provisioner (RMX3357 / MT6893)
# Stage 1 (--post-fs-data): Synchronous <0.8s fast-provision before zygote-start
# Stage 2 (--boot-completed): Late-start package-dependent modules & app profiles
# NEVER calls `ksud soft-reboot`!
# ============================================================================

STAGE="${1:---boot-completed}"

MARKER_EARLY="/data/adb/.ksu_early_seed_done"
MARKER_LATE="/data/adb/.ksu_modules_initial_provisioned"

KSUD="/system_ext/bin/ksud"
[ ! -x "$KSUD" ] && [ -x /system/bin/ksud ] && KSUD="/system/bin/ksud"
[ ! -x "$KSUD" ] && [ -x /data/adb/ksud ] && KSUD="/data/adb/ksud"
[ ! -x "$KSUD" ] && KSUD="$(command -v ksud 2>/dev/null)"

[ ! -x "$KSUD" ] && exit 0

# Gate: Check if KernelSU kernel driver is active
if ! "$KSUD" feature get su_compat >/dev/null 2>&1; then
    exit 0
fi

# ----------------------------------------------------------------------------
# STAGE 1: --post-fs-data (Synchronous before zygote-start, <1.0s execution)
# ----------------------------------------------------------------------------
if [ "$STAGE" = "--post-fs-data" ]; then
    # Keep the normal boot hook without restoring modules removed by the owner.
    if [ -f "$MARKER_EARLY" ] || [ -f "$MARKER_LATE" ]; then
        "$KSUD" post-fs-data >/dev/null 2>&1 || true
        exit 0
    fi

    # 1. Ensure /data/adb base hierarchy & ksud symlink
    mkdir -p /data/adb/ksu/bin /data/adb/modules /data/adb/hybrid-mount /data/adb/lspd/config /data/adb/post-fs-data.d
    chmod 0700 /data/adb
    ln -sf /system_ext/bin/ksud /data/adb/ksud

    # 2. Extract embedded busybox if missing
    if [ ! -x "/data/adb/ksu/bin/busybox" ]; then
        "$KSUD" debug extract-binary busybox /data/adb/ksu/bin/busybox 2>/dev/null || true
        chmod 0755 /data/adb/ksu/bin/busybox 2>/dev/null || true
    fi

    # 3. Pre-seed Hybrid-Mount config.toml & module_blacklist.toml
    if [ ! -f "/data/adb/hybrid-mount/config.toml" ]; then
        cat << "EOF" > /data/adb/hybrid-mount/config.toml
moduledir = "/data/adb/modules"
overlay_mode = "ext4"
disable_umount = false
default_mode = "overlay"
extra_mount = []

[rules]
EOF
        chmod 0644 /data/adb/hybrid-mount/config.toml
    fi

    if [ ! -f "/data/adb/hybrid-mount/module_blacklist.toml" ]; then
        cat << "EOF" > /data/adb/hybrid-mount/module_blacklist.toml
blacklist = ["Artemis_Genesis", "MoveCertificate", "ViPER4Android-RE-AIDL", "extreme_gt", "scene_systemless", "scene_swap_controller"]
EOF
        chmod 0644 /data/adb/hybrid-mount/module_blacklist.toml
    fi

    # 4. Pre-seed LSPosed / Vector modules_config.db (NO chcon to system_file!)
    if [ ! -f "/data/adb/lspd/config/modules_config.db" ] && [ -f "/system_ext/etc/ksu/modules_config.db" ]; then
        cp -f "/system_ext/etc/ksu/modules_config.db" "/data/adb/lspd/config/modules_config.db"
        chmod 0755 /data/adb/lspd /data/adb/lspd/config 2>/dev/null || true
        chmod 0600 /data/adb/lspd/config/modules_config.db 2>/dev/null || true
        chown -R root:root /data/adb/lspd 2>/dev/null || true
    fi

    # 5. Fast-provision early Zygisk & Metamodule directly into /data/adb/modules/<id>
    BB="/data/adb/ksu/bin/busybox"
    UNZIP_CMD="unzip"
    [ -x "$BB" ] && UNZIP_CMD="$BB unzip"

    # 5a. Hybrid-Mount (hybrid_mount / hybrid-mount)
    HM_ZIP="/system_ext/etc/ksu/Hybrid-Mount.zip"
    HM_DIR="/data/adb/modules/hybrid_mount"
    if [ ! -d "$HM_DIR" ] && [ ! -d "/data/adb/modules/hybrid-mount" ] && [ -f "$HM_ZIP" ]; then
        mkdir -p "$HM_DIR"
        $UNZIP_CMD -oq "$HM_ZIP" \
            "boot-completed.sh" "config.toml" "customize.sh" "emulated-soft-reboot.sh" \
            "metainstall.sh" "metamount.sh" "module.prop" "module_blacklist.toml" \
            "post-mount.sh" "uninstall.sh" "binaries/hybrid-mount-arm64" \
            "vfs/*" "webroot/*" -d "$HM_DIR" 2>/dev/null || true
        if [ -f "$HM_DIR/binaries/hybrid-mount-arm64" ]; then
            mv -f "$HM_DIR/binaries/hybrid-mount-arm64" "$HM_DIR/hybrid-mount"
            rm -rf "$HM_DIR/binaries" "$HM_DIR/lkm"
        fi
        chown -R 0:0 "$HM_DIR" 2>/dev/null || true
        find "$HM_DIR" -type d -exec chmod 0755 {} + 2>/dev/null || true
        find "$HM_DIR" -type f -exec chmod 0644 {} + 2>/dev/null || true
        chmod 0755 "$HM_DIR/hybrid-mount" "$HM_DIR/metamount.sh" "$HM_DIR/post-mount.sh" \
                   "$HM_DIR/boot-completed.sh" "$HM_DIR/metainstall.sh" "$HM_DIR/uninstall.sh" \
                   "$HM_DIR/emulated-soft-reboot.sh" 2>/dev/null || true
        ln -sfn "$HM_DIR" /data/adb/metamodule
    fi

    # 5b. NeoZygisk (zygisksu)
    NZ_ZIP="/system_ext/etc/ksu/NeoZygisk.zip"
    NZ_DIR="/data/adb/modules/zygisksu"
    if [ ! -d "$NZ_DIR" ] && [ -f "$NZ_ZIP" ]; then
        mkdir -p "$NZ_DIR/bin" "$NZ_DIR/lib" "$NZ_DIR/lib64"
        $UNZIP_CMD -oq "$NZ_ZIP" \
            "action.sh" "module.prop" "post-fs-data.sh" "service.sh" \
            "uninstall.sh" "sepolicy.rule" -d "$NZ_DIR" 2>/dev/null || true
        grep -q 'magisk' "$NZ_DIR/sepolicy.rule" 2>/dev/null && sed -i '/magisk/d' "$NZ_DIR/sepolicy.rule" 2>/dev/null || true
        $UNZIP_CMD -oqj "$NZ_ZIP" "bin/arm64-v8a/zygiskd" -d "$NZ_DIR/bin" 2>/dev/null || true
        [ -f "$NZ_DIR/bin/zygiskd" ] && mv -f "$NZ_DIR/bin/zygiskd" "$NZ_DIR/bin/zygiskd64"
        $UNZIP_CMD -oqj "$NZ_ZIP" "lib/arm64-v8a/libzygisk.so" -d "$NZ_DIR/lib64" 2>/dev/null || true
        $UNZIP_CMD -oqj "$NZ_ZIP" "lib/arm64-v8a/libzygisk_ptrace.so" -d "$NZ_DIR/bin" 2>/dev/null || true
        [ -f "$NZ_DIR/bin/libzygisk_ptrace.so" ] && mv -f "$NZ_DIR/bin/libzygisk_ptrace.so" "$NZ_DIR/bin/zygisk-ptrace64"
        chown -R 0:0 "$NZ_DIR" 2>/dev/null || true
        find "$NZ_DIR" -type d -exec chmod 0755 {} + 2>/dev/null || true
        find "$NZ_DIR" -type f -exec chmod 0644 {} + 2>/dev/null || true
        chmod 0755 "$NZ_DIR/bin"/* "$NZ_DIR/post-fs-data.sh" "$NZ_DIR/service.sh" \
                   "$NZ_DIR/action.sh" "$NZ_DIR/uninstall.sh" 2>/dev/null || true
        chcon -R u:object_r:system_lib_file:s0 "$NZ_DIR/lib" "$NZ_DIR/lib64" 2>/dev/null || true
    fi

    # 5c. Vector (zygisk_vector)
    VEC_ZIP="/system_ext/etc/ksu/Vector.zip"
    VEC_DIR="/data/adb/modules/zygisk_vector"
    if [ ! -d "$VEC_DIR" ] && [ -f "$VEC_ZIP" ]; then
        mkdir -p "$VEC_DIR/zygisk" "$VEC_DIR/bin" "$VEC_DIR/framework"
        $UNZIP_CMD -oq "$VEC_ZIP" \
            "module.prop" "action.sh" "service.sh" "uninstall.sh" "sepolicy.rule" \
            "framework/vector.dex" "cli" "daemon.apk" "daemon" "manager.apk" -d "$VEC_DIR" 2>/dev/null || true
        $UNZIP_CMD -oqj "$VEC_ZIP" "lib/armeabi-v7a/libzygisk.so" -d "$VEC_DIR/zygisk" 2>/dev/null || true
        [ -f "$VEC_DIR/zygisk/libzygisk.so" ] && mv -f "$VEC_DIR/zygisk/libzygisk.so" "$VEC_DIR/zygisk/armeabi-v7a.so"
        $UNZIP_CMD -oqj "$VEC_ZIP" "lib/arm64-v8a/libzygisk.so" -d "$VEC_DIR/zygisk" 2>/dev/null || true
        [ -f "$VEC_DIR/zygisk/libzygisk.so" ] && mv -f "$VEC_DIR/zygisk/libzygisk.so" "$VEC_DIR/zygisk/arm64-v8a.so"
        $UNZIP_CMD -oqj "$VEC_ZIP" "bin/armeabi-v7a/dex2oat" "bin/armeabi-v7a/liboat_hook.so" -d "$VEC_DIR/bin" 2>/dev/null || true
        [ -f "$VEC_DIR/bin/dex2oat" ] && mv -f "$VEC_DIR/bin/dex2oat" "$VEC_DIR/bin/dex2oat32"
        [ -f "$VEC_DIR/bin/liboat_hook.so" ] && mv -f "$VEC_DIR/bin/liboat_hook.so" "$VEC_DIR/bin/liboat_hook32.so"
        $UNZIP_CMD -oqj "$VEC_ZIP" "bin/arm64-v8a/dex2oat" "bin/arm64-v8a/liboat_hook.so" -d "$VEC_DIR/bin" 2>/dev/null || true
        [ -f "$VEC_DIR/bin/dex2oat" ] && mv -f "$VEC_DIR/bin/dex2oat" "$VEC_DIR/bin/dex2oat64"
        [ -f "$VEC_DIR/bin/liboat_hook.so" ] && mv -f "$VEC_DIR/bin/liboat_hook.so" "$VEC_DIR/bin/liboat_hook64.so"
        chown -R 0:0 "$VEC_DIR" 2>/dev/null || true
        find "$VEC_DIR" -type d -exec chmod 0755 {} + 2>/dev/null || true
        find "$VEC_DIR" -type f -exec chmod 0644 {} + 2>/dev/null || true
        chown -R 0:2000 "$VEC_DIR/bin" 2>/dev/null || true
        chmod 0755 "$VEC_DIR/bin"/* "$VEC_DIR/service.sh" "$VEC_DIR/action.sh" "$VEC_DIR/uninstall.sh" 2>/dev/null || true
        chmod 0744 "$VEC_DIR/daemon" "$VEC_DIR/cli" 2>/dev/null || true
    fi

    # Ensure Vector module post-fs-data.sh labels bin/ as xposed_file in u:r:ksu:s0 after sepolicy.rule load
    rm -f /data/adb/post-fs-data.d/00_vector_xposed_label.sh 2>/dev/null || true
    if [ -d "$VEC_DIR" ] && [ ! -f "$VEC_DIR/post-fs-data.sh" ]; then
        cat << "EOF" > "$VEC_DIR/post-fs-data.sh"
#!/system/bin/sh
MODDIR="${0%/*}"
[ -d "$MODDIR/bin" ] && chcon -R u:object_r:xposed_file:s0 "$MODDIR/bin" 2>/dev/null || true
EOF
        chmod 0755 "$VEC_DIR/post-fs-data.sh" 2>/dev/null || true
    fi

    touch "$MARKER_EARLY"

    # 6. Trigger ksud post-fs-data so sepolicy.rule, post-fs-data.sh, and metamodule mount run before Zygote!
    /data/adb/ksud post-fs-data >/dev/null 2>&1 || true
    exit 0
fi

# ----------------------------------------------------------------------------
# STAGE 2: --boot-completed (Runs at sys.boot_completed=1 when PMS is online)
# ----------------------------------------------------------------------------
[ -f "$MARKER_LATE" ] && exit 0

# Ensure busybox exists
if [ ! -x "/data/adb/ksu/bin/busybox" ]; then
    mkdir -p /data/adb/ksu/bin
    "$KSUD" debug extract-binary busybox /data/adb/ksu/bin/busybox 2>/dev/null || true
    chmod 0755 /data/adb/ksu/bin/busybox 2>/dev/null || true
fi

# Disable install-time risk detection (prevents network wget hang when offline)
"$KSUD" module risk disable >/dev/null 2>&1 || true

promote_updated_module() {
    mod_id="$1"
    if [ -d "/data/adb/modules_update/$mod_id" ]; then
        rm -rf "/data/adb/modules/$mod_id"
        mv -f "/data/adb/modules_update/$mod_id" "/data/adb/modules/$mod_id"
        rm -f "/data/adb/modules/$mod_id/update"
    fi
}

install_apk_safely() {
    src="$1"
    pkg="$2"
    if [ -f "$src" ] && ! pm path "$pkg" >/dev/null 2>&1; then
        apk_size=$(stat -c %s "$src" 2>/dev/null || wc -c < "$src" 2>/dev/null | tr -d '[:space:]')
        if [ -n "$apk_size" ] && [ "$apk_size" -gt 0 ] 2>/dev/null; then
            pm install -r -S "$apk_size" < "$src" >/dev/null 2>&1 || true
        fi
    fi
}

# Fallback: ensure core modules exist even if post-fs-data missed them
BB="/data/adb/ksu/bin/busybox"
UNZIP_CMD="unzip"
[ -x "$BB" ] && UNZIP_CMD="$BB unzip"

HM_DIR="/data/adb/modules/hybrid_mount"
if [ ! -d "$HM_DIR" ] && [ ! -d "/data/adb/modules/hybrid-mount" ] && [ -f "/system_ext/etc/ksu/Hybrid-Mount.zip" ]; then
    mkdir -p "$HM_DIR"
    $UNZIP_CMD -oq "/system_ext/etc/ksu/Hybrid-Mount.zip" \
        "boot-completed.sh" "config.toml" "customize.sh" "emulated-soft-reboot.sh" \
        "metainstall.sh" "metamount.sh" "module.prop" "module_blacklist.toml" \
        "post-mount.sh" "uninstall.sh" "binaries/hybrid-mount-arm64" \
        "vfs/*" "webroot/*" -d "$HM_DIR" 2>/dev/null || true
    if [ -f "$HM_DIR/binaries/hybrid-mount-arm64" ]; then
        mv -f "$HM_DIR/binaries/hybrid-mount-arm64" "$HM_DIR/hybrid-mount"
        rm -rf "$HM_DIR/binaries" "$HM_DIR/lkm"
    fi
    chown -R 0:0 "$HM_DIR" 2>/dev/null || true
    find "$HM_DIR" -type d -exec chmod 0755 {} + 2>/dev/null || true
    find "$HM_DIR" -type f -exec chmod 0644 {} + 2>/dev/null || true
    chmod 0755 "$HM_DIR/hybrid-mount" "$HM_DIR/metamount.sh" "$HM_DIR/post-mount.sh" \
               "$HM_DIR/boot-completed.sh" "$HM_DIR/metainstall.sh" "$HM_DIR/uninstall.sh" \
               "$HM_DIR/emulated-soft-reboot.sh" 2>/dev/null || true
    ln -sfn "$HM_DIR" /data/adb/metamodule
fi

NZ_DIR="/data/adb/modules/zygisksu"
if [ ! -d "$NZ_DIR" ] && [ -f "/system_ext/etc/ksu/NeoZygisk.zip" ]; then
    mkdir -p "$NZ_DIR/bin" "$NZ_DIR/lib" "$NZ_DIR/lib64"
    $UNZIP_CMD -oq "/system_ext/etc/ksu/NeoZygisk.zip" \
        "action.sh" "module.prop" "post-fs-data.sh" "service.sh" \
        "uninstall.sh" "sepolicy.rule" -d "$NZ_DIR" 2>/dev/null || true
    grep -q 'magisk' "$NZ_DIR/sepolicy.rule" 2>/dev/null && sed -i '/magisk/d' "$NZ_DIR/sepolicy.rule" 2>/dev/null || true
    $UNZIP_CMD -oqj "/system_ext/etc/ksu/NeoZygisk.zip" "bin/arm64-v8a/zygiskd" -d "$NZ_DIR/bin" 2>/dev/null || true
    [ -f "$NZ_DIR/bin/zygiskd" ] && mv -f "$NZ_DIR/bin/zygiskd" "$NZ_DIR/bin/zygiskd64"
    $UNZIP_CMD -oqj "/system_ext/etc/ksu/NeoZygisk.zip" "lib/arm64-v8a/libzygisk.so" -d "$NZ_DIR/lib64" 2>/dev/null || true
    $UNZIP_CMD -oqj "/system_ext/etc/ksu/NeoZygisk.zip" "lib/arm64-v8a/libzygisk_ptrace.so" -d "$NZ_DIR/bin" 2>/dev/null || true
    [ -f "$NZ_DIR/bin/libzygisk_ptrace.so" ] && mv -f "$NZ_DIR/bin/libzygisk_ptrace.so" "$NZ_DIR/bin/zygisk-ptrace64"
    chown -R 0:0 "$NZ_DIR" 2>/dev/null || true
    find "$NZ_DIR" -type d -exec chmod 0755 {} + 2>/dev/null || true
    find "$NZ_DIR" -type f -exec chmod 0644 {} + 2>/dev/null || true
    chmod 0755 "$NZ_DIR/bin"/* "$NZ_DIR/post-fs-data.sh" "$NZ_DIR/service.sh" \
               "$NZ_DIR/action.sh" "$NZ_DIR/uninstall.sh" 2>/dev/null || true
    chcon -R u:object_r:system_lib_file:s0 "$NZ_DIR/lib" "$NZ_DIR/lib64" 2>/dev/null || true
fi

VEC_DIR="/data/adb/modules/zygisk_vector"
if [ ! -d "$VEC_DIR" ] && [ -f "/system_ext/etc/ksu/Vector.zip" ]; then
    mkdir -p "$VEC_DIR/zygisk" "$VEC_DIR/bin" "$VEC_DIR/framework"
    $UNZIP_CMD -oq "/system_ext/etc/ksu/Vector.zip" \
        "module.prop" "action.sh" "service.sh" "uninstall.sh" "sepolicy.rule" \
        "framework/vector.dex" "cli" "daemon.apk" "daemon" "manager.apk" -d "$VEC_DIR" 2>/dev/null || true
    $UNZIP_CMD -oqj "/system_ext/etc/ksu/Vector.zip" "lib/armeabi-v7a/libzygisk.so" -d "$VEC_DIR/zygisk" 2>/dev/null || true
    [ -f "$VEC_DIR/zygisk/libzygisk.so" ] && mv -f "$VEC_DIR/zygisk/libzygisk.so" "$VEC_DIR/zygisk/armeabi-v7a.so"
    $UNZIP_CMD -oqj "/system_ext/etc/ksu/Vector.zip" "lib/arm64-v8a/libzygisk.so" -d "$VEC_DIR/zygisk" 2>/dev/null || true
    [ -f "$VEC_DIR/zygisk/libzygisk.so" ] && mv -f "$VEC_DIR/zygisk/libzygisk.so" "$VEC_DIR/zygisk/arm64-v8a.so"
    $UNZIP_CMD -oqj "/system_ext/etc/ksu/Vector.zip" "bin/armeabi-v7a/dex2oat" "bin/armeabi-v7a/liboat_hook.so" -d "$VEC_DIR/bin" 2>/dev/null || true
    [ -f "$VEC_DIR/bin/dex2oat" ] && mv -f "$VEC_DIR/bin/dex2oat" "$VEC_DIR/bin/dex2oat32"
    [ -f "$VEC_DIR/bin/liboat_hook.so" ] && mv -f "$VEC_DIR/bin/liboat_hook.so" "$VEC_DIR/bin/liboat_hook32.so"
    $UNZIP_CMD -oqj "/system_ext/etc/ksu/Vector.zip" "bin/arm64-v8a/dex2oat" "bin/arm64-v8a/liboat_hook.so" -d "$VEC_DIR/bin" 2>/dev/null || true
    [ -f "$VEC_DIR/bin/dex2oat" ] && mv -f "$VEC_DIR/bin/dex2oat" "$VEC_DIR/bin/dex2oat64"
    [ -f "$VEC_DIR/bin/liboat_hook.so" ] && mv -f "$VEC_DIR/bin/liboat_hook.so" "$VEC_DIR/bin/liboat_hook64.so"
    chown -R 0:0 "$VEC_DIR" 2>/dev/null || true
    find "$VEC_DIR" -type d -exec chmod 0755 {} + 2>/dev/null || true
    find "$VEC_DIR" -type f -exec chmod 0644 {} + 2>/dev/null || true
    chown -R 0:2000 "$VEC_DIR/bin" 2>/dev/null || true
    chmod 0755 "$VEC_DIR/bin"/* "$VEC_DIR/service.sh" "$VEC_DIR/action.sh" "$VEC_DIR/uninstall.sh" 2>/dev/null || true
    chmod 0744 "$VEC_DIR/daemon" "$VEC_DIR/cli" 2>/dev/null || true
fi

# Repair existing NeoZygisk/Vector installations and trigger ksud services cleanly inside u:r:ksu:s0
rm -f /data/adb/post-fs-data.d/00_vector_xposed_label.sh 2>/dev/null || true
[ -f "$NZ_DIR/sepolicy.rule" ] && grep -q 'magisk' "$NZ_DIR/sepolicy.rule" 2>/dev/null && sed -i '/magisk/d' "$NZ_DIR/sepolicy.rule" 2>/dev/null || true
if [ -d "$VEC_DIR" ] && [ ! -f "$VEC_DIR/post-fs-data.sh" ]; then
    cat << "EOF" > "$VEC_DIR/post-fs-data.sh"
#!/system/bin/sh
MODDIR="${0%/*}"
[ -d "$MODDIR/bin" ] && chcon -R u:object_r:xposed_file:s0 "$MODDIR/bin" 2>/dev/null || true
EOF
    chmod 0755 "$VEC_DIR/post-fs-data.sh" 2>/dev/null || true
    [ -f "$VEC_DIR/sepolicy.rule" ] && "$KSUD" sepolicy apply "$VEC_DIR/sepolicy.rule" >/dev/null 2>&1 || true
    mkdir -p /data/neocore 2>/dev/null || true
    printf 'allow neocore_init xposed_file dir *\nallow neocore_init xposed_file file *\n' > /data/neocore/.vec_relabel.rule 2>/dev/null || true
    [ -f /data/neocore/.vec_relabel.rule ] && "$KSUD" sepolicy apply /data/neocore/.vec_relabel.rule >/dev/null 2>&1 || true
    rm -f /data/neocore/.vec_relabel.rule 2>/dev/null || true
    sh "$VEC_DIR/post-fs-data.sh" 2>/dev/null || true
fi

# Ensure Vector daemon is running via ksud services (runs in u:r:ksu:s0)
if [ -d "$VEC_DIR" ] && ! ps -ef | grep -v grep | grep -E "vectord|zygisk_vector/daemon" >/dev/null 2>&1; then
    "$KSUD" services >/dev/null 2>&1 || true
fi

# 1. Install zygisk-detach if missing
if [ ! -d "/data/adb/modules/zygisk-detach" ] && [ -f "/system_ext/etc/ksu/zygisk-detach.zip" ]; then
    "$KSUD" module install "/system_ext/etc/ksu/zygisk-detach.zip" >/dev/null 2>&1 || true
    promote_updated_module "zygisk-detach"
fi

# 2. Install HMA-OSS if missing (checks both hma_oss_zygisk and hma-oss paths)
if [ ! -d "/data/adb/modules/hma_oss_zygisk" ] && [ ! -d "/data/adb/modules/hma-oss" ] && [ -f "/system_ext/etc/ksu/HMA-OSS.zip" ]; then
    "$KSUD" module install "/system_ext/etc/ksu/HMA-OSS.zip" >/dev/null 2>&1 || true
    promote_updated_module "hma_oss_zygisk"
    promote_updated_module "hma-oss"
fi

# 3. Install bitperfect_audio if missing
if [ ! -d "/data/adb/modules/bitperfect_audio" ] && [ -f "/system_ext/etc/ksu/bitperfect_audio.zip" ]; then
    "$KSUD" module install "/system_ext/etc/ksu/bitperfect_audio.zip" >/dev/null 2>&1 || true
    promote_updated_module "bitperfect_audio"
fi

# 4. Safely install Vector manager and HMA-OSS manager APKs via stdin stream
install_apk_safely "/data/adb/modules/zygisk_vector/manager.apk" "org.matrix.vector.manager"
install_apk_safely "/data/adb/modules/hma_oss_zygisk/manager.apk" "org.frknkrc44.hma_oss"

touch "$MARKER_LATE"
sync

# 5. Configure KernelSU non-root app profiles (umount_modules=false) for target hooked packages
if [ -f "/data/system/packages.list" ]; then
    awk '
    BEGIN {
        split("com.android.systemui com.oplus.aod com.oplus.wallpapers com.oplus.variui com.oplus.uiengine net.oneplus.widget com.coloros.alarmclock com.google.android.deskclock com.oneplus.deskclock com.android.launcher com.oplus.onelauncher com.android.vending", pkgs)
        for (i in pkgs) target[pkgs[i]] = 1
    }
    $1 in target && $2 >= 10000 {
        printf "{\"key\":\"%s\",\"uid\":%s,\"allow_su\":false,\"non_root\":{\"use_default\":false,\"umount_modules\":false}}\n", $1, $2
    }' /data/system/packages.list 2>/dev/null | while IFS= read -r json_entry; do
        printf '%s\n' "$json_entry" | /system_ext/bin/ksud profile set - >/dev/null 2>&1 || true
    done
fi

exit 0
