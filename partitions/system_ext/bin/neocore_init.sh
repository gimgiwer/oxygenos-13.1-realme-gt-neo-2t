#!/system/bin/sh
# ==============================================================================
# NeoCore Kernel & System In-ROM Native Companion (RMX3357 / MT6893)
# Author: gimgiwer (Integrated natively into OxygenOS 13.1 ROM)
# ==============================================================================

write_node() {
    [ -w "$1" ] && echo "$2" > "$1" 2>/dev/null
}

# Bluetooth LDAC & Housekeeping Affinity Pinning (Restricted strictly to LITTLE cores 0-3)
# Prevents LDAC encoder threads & BT HAL from migrating to big Cortex-A78 cores (saves ~20%/h during Spotify playback)
sync_bt_affinity() {
    bt_pid=$(pidof com.android.bluetooth 2>/dev/null)
    if [ -n "$bt_pid" ]; then
        for _pid in $bt_pid; do
            for task in /proc/"$_pid"/task/*; do
                [ -r "$task/comm" ] || continue
                read -r comm < "$task/comm" 2>/dev/null
                case "$comm" in
                    bt_a2dp_source_*|bt_stack_manage*|bta_media_*|BluetoothA2dp*)
                        tid="${task##*/}"
                        taskset -p 0f "$tid" >/dev/null 2>&1
                        ;;
                esac
            done
        done
    fi

    hal_pid=$(pidof android.hardware.bluetooth@1.1-service-mediatek 2>/dev/null)
    if [ -n "$hal_pid" ]; then
        for _pid in $hal_pid; do
            for task in /proc/"$_pid"/task/*; do
                [ -d "$task" ] || continue
                tid="${task##*/}"
                taskset -p 0f "$tid" >/dev/null 2>&1
            done
        done
    fi

    # Dynamic Hardware Interrupts Affinity (Resolve virq from /proc/interrupts, skip GIC PPIs < 32)
    if [ -r /proc/interrupts ]; then
        for irq in $(awk '/BTIF_WAKEUP_IRQ|BTCVSD_ISR_Handle|btif|subsys-bt|ufshcd|ufshci/ {gsub(/:/, "", $1); if ($1 + 0 >= 32) print $1}' /proc/interrupts 2>/dev/null); do
            [ -f "/proc/irq/$irq/smp_affinity" ] && echo 0f > "/proc/irq/$irq/smp_affinity" 2>/dev/null
        done
    fi

    # Baseband RIL & Housekeeping monitors to LITTLE cores (as authored in neocore companion module)
    for s in mtkfusionrild android.hardware.health@2.1-service android.hardware.power.stats-impl.oplus android.hardware.thermal@2.0-service.mtk; do
        spid=$(pidof "$s" 2>/dev/null)
        if [ -n "$spid" ]; then
            for _pid in $spid; do
                [ -w /dev/cpuset/system-background/cgroup.procs ] && echo "$_pid" > /dev/cpuset/system-background/cgroup.procs 2>/dev/null
                for task in /proc/"$_pid"/task/*; do
                    [ -d "$task" ] || continue
                    tid="${task##*/}"
                    taskset -p 0f "$tid" >/dev/null 2>&1
                done
            done
        fi
    done
}

if [ "$1" = "--sync-bt" ]; then
    sync_bt_affinity
    exit 0
fi

NEOCORE_DIR="/data/neocore"
mkdir -p "$NEOCORE_DIR" 2>/dev/null || true

# 1. Stop HANS freezer & unused baseband/debug loggers (static props set in power_sync.rc on boot)
stop hans 2>/dev/null
for svc in emdlogger connsyslogger mobile_log_d bt_dump wifi_dump lbs_dbg netdiag; do
    stop "$svc" 2>/dev/null
done

# 2. Storage & UFS 3.1 Queue Optimization (VFS hardening set natively in power_sync.rc on boot)
for dev in /sys/block/sd*; do
    if [ -d "$dev/queue" ]; then
        write_node "$dev/queue/nr_requests" 256
        write_node "$dev/queue/read_ahead_kb" 256
        write_node "$dev/queue/rq_affinity" 1
        write_node "$dev/queue/nomerges" 0
        write_node "$dev/queue/add_random" 0
    fi
done

# 3. Virtual Memory Tuning (vfs_cache_pressure set natively in power_sync.rc on boot)
write_node /proc/sys/vm/swappiness 100
write_node /proc/sys/vm/watermark_scale_factor 150

# 4. TCP Network Optimization
write_node /proc/sys/net/ipv4/tcp_congestion_control cubic
write_node /proc/sys/net/ipv4/tcp_ecn 2
write_node /proc/sys/net/ipv4/tcp_slow_start_after_idle 0
write_node /proc/sys/net/ipv4/tcp_autocorking 0
write_node /proc/sys/net/ipv4/tcp_fastopen 3

# 5. GED DVFS margins (scheduler migration sysctls set natively in power_sync.rc on boot)
write_node /sys/module/ged/parameters/gx_force_cpu_boost 0
write_node /sys/module/ged/parameters/boost_amp 1
write_node /sys/kernel/ged/hal/dvfs_margin_value 15
write_node /sys/module/ged/parameters/gx_fb_dvfs_margin 150

# 8. Cpusets
write_node /dev/cpuset/restricted/cpus 0-3
write_node /dev/cpuset/foreground/cpus 0-7

# 9. Run initial Bluetooth, IRQ & housekeeping affinity sync
sync_bt_affinity

# 10. Disable kernel Wi-Fi debug verbosity
write_node /proc/net/wlan/dbgLevel "0xff:0x00"

# 11. Gboard Pixel Exclusive Feature Auto-Provisioning & Cloud Sync Protection
provision_gboard_flags() {
    GB_SRC="/system_ext/etc/gboard"
    [ -d "$GB_SRC" ] || return 0

    GB_PKG="com.google.android.inputmethod.latin"
    GB_DE_DIR="/data/user_de/0/${GB_PKG}/shared_prefs"
    GB_CE_DIR="/data/data/${GB_PKG}/shared_prefs"

    GB_OWNER=""
    if [ -d "/data/data/${GB_PKG}" ]; then
        GB_OWNER=$(stat -c '%u:%g' "/data/data/${GB_PKG}" 2>/dev/null)
    elif [ -d "/data/user_de/0/${GB_PKG}" ]; then
        GB_OWNER=$(stat -c '%u:%g' "/data/user_de/0/${GB_PKG}" 2>/dev/null)
    fi
    [ -n "$GB_OWNER" ] || return 0

    TARGET_DIRS="$GB_DE_DIR"
    if [ -d "/data/data/${GB_PKG}" ] && [ -w "/data/data/${GB_PKG}" ]; then
        TARGET_DIRS="$TARGET_DIRS $GB_CE_DIR"
    fi

    for GB_DST in $TARGET_DIRS; do
        parent="${GB_DST%/shared_prefs}"
        [ -d "$parent" ] || continue
        mkdir -p "$GB_DST" 2>/dev/null
        # If flag_value is missing or mutable (overwritten by Google sync), enforce template and lock with chattr +i
        if [ ! -f "$GB_DST/flag_value.xml" ] || ! lsattr "$GB_DST/flag_value.xml" 2>/dev/null | grep -q 'i'; then
            chattr -i "$GB_DST/flag_value.xml" 2>/dev/null || true
            cp -f "${GB_SRC}/flag_value.xml" "$GB_DST/flag_value.xml" 2>/dev/null
            cp -f "${GB_SRC}/flag_override.xml" "$GB_DST/flag_override.xml" 2>/dev/null
            chmod 660 "$GB_DST/flag_value.xml" "$GB_DST/flag_override.xml" 2>/dev/null
            chown -R "$GB_OWNER" "$GB_DST" 2>/dev/null
            chattr +i "$GB_DST/flag_value.xml" 2>/dev/null || true
            if command -v restorecon >/dev/null 2>&1; then
                restorecon -DR "$GB_DST" 2>/dev/null
            fi
        fi
    done

    # Ensure system haptic feedback is enabled in Gboard preferences
    for PREF_DIR in $TARGET_DIRS; do
        PREF_FILE="${PREF_DIR}/com.google.android.inputmethod.latin_preferences.xml"
        if [ -f "$PREF_FILE" ] && ! grep -q "pref_key_use_system_vibration" "$PREF_FILE"; then
            tmp_pref="${PREF_FILE}.tmp"
            grep -v '</map>' "$PREF_FILE" > "$tmp_pref" 2>/dev/null || true
            cat << 'EOF' >> "$tmp_pref"
    <boolean name="pref_key_use_system_vibration" value="true" />
    <boolean name="pref_key_enable_vibrate_on_keypress" value="true" />
    <string name="pref_key_key_press_vibration_duration">10</string>
</map>
EOF
            if [ -s "$tmp_pref" ]; then
                mv -f "$tmp_pref" "$PREF_FILE" 2>/dev/null
                chown "$GB_OWNER" "$PREF_FILE" 2>/dev/null || true
                chmod 660 "$PREF_FILE" 2>/dev/null || true
            else
                rm -f "$tmp_pref" 2>/dev/null
            fi
        fi
    done
}

provision_gboard_flags

# 13. Dynamic Power Settings Watcher (ColorOS Power Tiles & GT Mode Sync)
# Fast non-blocking XML parser: eliminates app_process (Dalvik/ART VM) overhead of 'settings get'
parse_xml_setting() {
    _xml="$1"
    _key="$2"
    [ -r "$_xml" ] || return 1
    # Match <setting ... name="KEY" ... value="VAL" ... /> or value before name
    # [^>]* guarantees the regex will not cross XML tag boundaries on compacted lines
    sed -n -E "
        s/.*<setting[^>]*[[:space:]]name=\"${_key}\"[^>]*[[:space:]]value=\"([^\"]*)\".*/\1/p;
        s/.*<setting[^>]*[[:space:]]value=\"([^\"]*)\"[^>]*[[:space:]]name=\"${_key}\".*/\1/p
    " "$_xml" 2>/dev/null | head -n 1
}

SYS_SETTINGS_XML="/data/system/users/0/settings_system.xml"
GLOB_SETTINGS_XML="/data/system/users/0/settings_global.xml"
_cached_gt=""
_cached_super=""
_cached_low=""

sync_power_profile() {
    [ -w /proc/sys/kernel/sched_power_profile ] || return 0

    read -r _up _ < /proc/uptime 2>/dev/null
    _sec="${_up%%.*}"
    _frac="${_up#*.}"
    _dec="${_frac%${_frac#?}}"
    _ts="$(( _sec * 10 + ${_dec:-0} ))"
    if [ "$(( _ts - ${_last_sync_ts:-0} ))" -lt 3 ]; then
        if [ ! -f "${NEOCORE_DIR}/.sync_deferred" ]; then
            touch "${NEOCORE_DIR}/.sync_deferred" 2>/dev/null
            ( sleep 1; rm -f "${NEOCORE_DIR}/.sync_deferred" 2>/dev/null; sync_power_profile ) >/dev/null 2>&1 &
        fi
        return 0
    fi
    _last_sync_ts=$_ts

    if [ -r "$SYS_SETTINGS_XML" ]; then
        _val=$(parse_xml_setting "$SYS_SETTINGS_XML" "gt_mode_state_setting")
        [ -n "$_val" ] && _cached_gt="$_val"
        _val=$(parse_xml_setting "$SYS_SETTINGS_XML" "super_powersave_mode_state")
        [ -n "$_val" ] && _cached_super="$_val"
    fi

    if [ -r "$GLOB_SETTINGS_XML" ]; then
        _val=$(parse_xml_setting "$GLOB_SETTINGS_XML" "low_power")
        [ -n "$_val" ] && _cached_low="$_val"
    fi

    # Granular fallbacks for early boot before SettingsProvider flushes to disk
    [ -z "$_cached_gt" ] && _cached_gt=$(getprop sys.oplus.high.performance 2>/dev/null)
    [ -z "$_cached_gt" ] && _cached_gt=$(settings get system gt_mode_state_setting 2>/dev/null)
    [ -z "$_cached_super" ] && _cached_super=$(settings get system super_powersave_mode_state 2>/dev/null)
    [ -z "$_cached_low" ] && _cached_low=$(settings get global low_power 2>/dev/null)

    if [ "$_cached_gt" = "1" ]; then
        target_profile=3
        profile_name="GT Mode"
    else
        if [ "$_cached_super" = "1" ]; then
            target_profile=0
            profile_name="Super Power Saving"
        else
            if [ "$_cached_low" = "1" ]; then
                target_profile=1
                profile_name="Power Saving"
            else
                target_profile=2
                profile_name="Balanced"
            fi
        fi
    fi

    if [ "$target_profile" -ne "${last_profile:--1}" ]; then
        if [ "$target_profile" -eq 0 ]; then
            [ -w /proc/ppm/policy/forcelimit_cpu_core ] && printf "%s\n" "-1 -1 0 0 -1 -1" > /proc/ppm/policy/forcelimit_cpu_core 2>/dev/null
        else
            [ -w /proc/ppm/policy/forcelimit_cpu_core ] && printf "%s\n" "-1 -1 -1 -1 -1 -1" > /proc/ppm/policy/forcelimit_cpu_core 2>/dev/null
        fi

        if [ "$target_profile" -eq 0 ] || [ "$target_profile" -eq 1 ]; then
            [ -w /sys/kernel/ged/hal/dvfs_margin_value ] && echo 10 > /sys/kernel/ged/hal/dvfs_margin_value 2>/dev/null
            [ -w /sys/module/ged/parameters/gx_fb_dvfs_margin ] && echo 100 > /sys/module/ged/parameters/gx_fb_dvfs_margin 2>/dev/null
        else
            [ -w /sys/kernel/ged/hal/dvfs_margin_value ] && echo 15 > /sys/kernel/ged/hal/dvfs_margin_value 2>/dev/null
            [ -w /sys/module/ged/parameters/gx_fb_dvfs_margin ] && echo 150 > /sys/module/ged/parameters/gx_fb_dvfs_margin 2>/dev/null
        fi

        echo "$target_profile" > /proc/sys/kernel/sched_power_profile 2>/dev/null
        setprop sys.neocore.power_profile "$target_profile"
        last_profile=$target_profile
    fi
}

# Initial synchronization
sync_power_profile

# Dynamic power profiles are synchronized via init.rc property triggers

# 14. Hardware Bypass Charging sysfs permissions (preserve native sysfs_battery_supply SELinux label)
CHG_NODE="/sys/class/oplus_chg/battery/mmi_charging_enable"
if [ -e "$CHG_NODE" ]; then
    chown system:system "$CHG_NODE" 2>/dev/null
    chmod 0666 "$CHG_NODE" 2>/dev/null
fi

# 15. Third-Party Dark Mode XML Auto-Provisioning & Default Disabled State
DARKMODE_DIR="/data/oplus/os/darkmode"
DARKMODE_XML="$DARKMODE_DIR/sys_dark_mode_third_app_managed.xml"
STOCK_XML="/system_ext/oplus/sys_dark_mode_third_app_managed.xml"
if [ ! -f "$DARKMODE_XML" ]; then
    mkdir -p "$DARKMODE_DIR" 2>/dev/null
    if [ -f "$STOCK_XML" ]; then
        cp -f "$STOCK_XML" "$DARKMODE_XML" 2>/dev/null
    fi
    chmod 0775 "$DARKMODE_DIR" 2>/dev/null
    chmod 0660 "$DARKMODE_XML" 2>/dev/null
    chown -R system:system "$DARKMODE_DIR" 2>/dev/null
    if command -v restorecon >/dev/null 2>&1; then
        restorecon -R "$DARKMODE_DIR" 2>/dev/null
    fi
fi
if [ ! -f "${NEOCORE_DIR}/.neocore_darkmode_opcompat_init" ] && [ ! -f /data/system/.neocore_darkmode_opcompat_init ]; then
    settings put system customize_darkmode_opcompat 0 && touch "${NEOCORE_DIR}/.neocore_darkmode_opcompat_init" 2>/dev/null
fi

# 16. Purge non-functional Pixel Now Playing entries (hardware incompatible with MT6893 DSP)
if [ ! -f "${NEOCORE_DIR}/.neocore_ambient_disabled" ] && [ ! -f /data/system/.neocore_ambient_disabled ]; then
    for cmp in AmbientMusicSettingsActivity AmbientMusicNotificationsSettingsActivity AmbientMusicSetupWizardActivity AmbientMusicHistoryActivity history.HistoryActivity history.AddShortcutActivity; do
        pm disable "com.google.android.as/com.google.intelligence.sense.ambientmusic.$cmp" >/dev/null 2>&1
    done
    touch "${NEOCORE_DIR}/.neocore_ambient_disabled" 2>/dev/null
fi

# 17. Enforce Smart AOD Music capability on MT6893; seed default switches once so user toggle survives reboot
settings put secure aod_media_support 1
if [ ! -f /data/adb/.neocore_aod_scene_init ]; then
    settings put secure Setting_AodSceneMusicSwitchEnable 1
    settings put secure Setting_AodSceneInfoSwitchEnable 1
    mkdir -p /data/adb 2>/dev/null
    touch /data/adb/.neocore_aod_scene_init 2>/dev/null
fi
