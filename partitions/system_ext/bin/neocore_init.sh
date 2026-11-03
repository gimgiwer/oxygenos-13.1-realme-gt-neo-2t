#!/system/bin/sh
# ==============================================================================
# NeoCore Kernel & System In-ROM Native Companion (RMX3357 / MT6893)
# Author: gimgiwer (Integrated natively into OxygenOS 13.1 ROM)
# ==============================================================================

write_node() {
    [ -w "$1" ] && echo "$2" > "$1" 2>/dev/null
}

# 0. Enable hardware A2DP offload for SBC and AAC on MediaTek DSP
setprop persist.bluetooth.a2dp_offload.disabled false

# 1. Disable aggressive ColorOS HANS freezer (preserves real-time notifications and background sync)
setprop persist.vendor.enable.hans false
setprop persist.sys.hans.enable false
setprop sys.hans.enable false
stop hans 2>/dev/null

# 2. Stop unused baseband and debugging loggers (saving RAM and flash wear)
for svc in emdlogger connsyslogger mobile_log_d bt_dump wifi_dump lbs_dbg netdiag; do
    stop "$svc" 2>/dev/null
done

# 3. VFS Security Hardening
write_node /proc/sys/fs/protected_symlinks 1
write_node /proc/sys/fs/protected_hardlinks 1
write_node /proc/sys/fs/protected_fifos 2
write_node /proc/sys/fs/protected_regular 2

# 4. Storage & UFS 3.1 Queue Optimization
for dev in /sys/block/sd*; do
    if [ -d "$dev/queue" ]; then
        write_node "$dev/queue/nr_requests" 256
        write_node "$dev/queue/read_ahead_kb" 256
        write_node "$dev/queue/rq_affinity" 1
        write_node "$dev/queue/nomerges" 0
        write_node "$dev/queue/add_random" 0
    fi
done

# 5. Virtual Memory Tuning
write_node /proc/sys/vm/swappiness 100
write_node /proc/sys/vm/watermark_scale_factor 150
write_node /proc/sys/vm/vfs_cache_pressure 100

# 6. TCP Network Optimization
write_node /proc/sys/net/ipv4/tcp_congestion_control cubic
write_node /proc/sys/net/ipv4/tcp_ecn 2
write_node /proc/sys/net/ipv4/tcp_slow_start_after_idle 0
write_node /proc/sys/net/ipv4/tcp_autocorking 0
write_node /proc/sys/net/ipv4/tcp_fastopen 3

# 7. Sched migration cost & GED DVFS margins
write_node /proc/sys/kernel/sched_migration_cost_ns 200000
write_node /proc/sys/kernel/timer_migration 1
write_node /sys/module/ged/parameters/gx_force_cpu_boost 0
write_node /sys/module/ged/parameters/boost_amp 1
write_node /sys/kernel/ged/hal/dvfs_margin_value 15
write_node /sys/module/ged/parameters/gx_fb_dvfs_margin 150

# 8. Cpusets
write_node /dev/cpuset/restricted/cpus 0-3
write_node /dev/cpuset/foreground/cpus 0-7

# 9. Bluetooth LDAC & Housekeeping Affinity Pinning (Restricted strictly to LITTLE cores 0-3)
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
                        [ -w /dev/cpuset/system-background/tasks ] && echo "$tid" > /dev/cpuset/system-background/tasks 2>/dev/null
                        taskset -p 0f "$tid" >/dev/null 2>&1
                        ;;
                esac
            done
        done
    fi

    hal_pid=$(pidof android.hardware.bluetooth@1.1-service-mediatek 2>/dev/null)
    if [ -n "$hal_pid" ]; then
        for _pid in $hal_pid; do
            [ -w /dev/cpuset/system-background/cgroup.procs ] && echo "$_pid" > /dev/cpuset/system-background/cgroup.procs 2>/dev/null
            for task in /proc/"$_pid"/task/*; do
                [ -d "$task" ] || continue
                tid="${task##*/}"
                taskset -p 0f "$tid" >/dev/null 2>&1
            done
        done
    fi

    # Hardware Interrupts Affinity (Pin MediaTek BT DMA & Wakeup IRQs to LITTLE Cores)
    [ -w /proc/irq/18/smp_affinity ] && echo 01 > /proc/irq/18/smp_affinity 2>/dev/null   # TX DMA -> Core 0
    [ -w /proc/irq/19/smp_affinity ] && echo 02 > /proc/irq/19/smp_affinity 2>/dev/null   # RX DMA -> Core 1
    [ -w /proc/irq/228/smp_affinity ] && echo 04 > /proc/irq/228/smp_affinity 2>/dev/null # BT Wakeup -> Core 2
    [ -w /proc/irq/17/smp_affinity ] && echo 08 > /proc/irq/17/smp_affinity 2>/dev/null   # BTIF -> Core 3
    [ -w /proc/irq/281/smp_affinity ] && echo 08 > /proc/irq/281/smp_affinity 2>/dev/null # BTCVSD -> Core 3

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

# Run initial affinity sync
sync_bt_affinity

# 10. Disable kernel Wi-Fi debug verbosity
write_node /proc/net/wlan/dbgLevel "0xff:0x00"

# 11. Background event listener: re-pin LDAC threads dynamically on Bluetooth connect/disconnect
(
    if [ -x /system/bin/inotifyd ] && [ -d /data/misc/bluetooth ]; then
        inotifyd - /data/misc/bluetooth:cy 2>/dev/null | while read -r event dir file; do
            case "$file" in
                cached_hci*|*bt*|*blue*)
                    sync_bt_affinity
                    ;;
            esac
        done
    fi
) &
# 12. Gboard Pixel Exclusive Feature Auto-Provisioning (DirectBoot Aware & Post-Boot DE)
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

    for target in "$GB_DE_DIR" "$GB_CE_DIR"; do
        parent="${target%/shared_prefs}"
        [ -d "$parent" ] || continue
        mkdir -p "$target" 2>/dev/null
        cp -f "${GB_SRC}/flag_value.xml" "$target/flag_value.xml" 2>/dev/null
        cp -f "${GB_SRC}/flag_override.xml" "$target/flag_override.xml" 2>/dev/null
        chmod 660 "$target/flag_value.xml" "$target/flag_override.xml" 2>/dev/null
        chown -R "$GB_OWNER" "$target" 2>/dev/null
        if command -v restorecon >/dev/null 2>&1; then
            restorecon -R "$target" 2>/dev/null
        fi
    done
}

provision_gboard_flags

# 13. KernelSU Module Auto-Installer (Hybrid-Mount & NeoZygisk)
[ -x /system_ext/bin/ksu_module_installer.sh ] && /system_ext/bin/ksu_module_installer.sh

# 14. Dynamic Power Settings Watcher (ColorOS Power Tiles & GT Mode Sync)
sync_power_profile() {
    [ -w /proc/sys/kernel/sched_power_profile ] || return 0

    read -r _up _ < /proc/uptime 2>/dev/null
    _sec="${_up%%.*}"
    _frac="${_up#*.}"
    _dec="${_frac%${_frac#?}}"
    _ts="$(( _sec * 10 + ${_dec:-0} ))"
    if [ "$(( _ts - ${_last_sync_ts:-0} ))" -lt 3 ]; then
        if [ ! -f /dev/cpuset/.sync_deferred ]; then
            touch /dev/cpuset/.sync_deferred 2>/dev/null
            ( sleep 1; rm -f /dev/cpuset/.sync_deferred 2>/dev/null; sync_power_profile ) >/dev/null 2>&1 &
        fi
        return 0
    fi
    _last_sync_ts=$_ts

    gt_val=$(settings get system gt_mode_state_setting 2>/dev/null)
    if [ "$gt_val" = "1" ]; then
        target_profile=3
        profile_name="GT Mode"
    else
        super_val=$(settings get system super_powersave_mode_state 2>/dev/null)
        if [ "$super_val" = "1" ]; then
            target_profile=0
            profile_name="Super Power Saving"
        else
            eco_val=$(settings get global low_power 2>/dev/null)
            if [ "$eco_val" = "1" ]; then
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

# Background inotify watcher for system settings
(
    TARGET_DIR="/data/system/users/0"
    if [ -x /system/bin/inotifyd ]; then
        while true; do
            if [ -d "$TARGET_DIR" ]; then
                inotifyd - "$TARGET_DIR:cy" 2>/dev/null | while read -r event dir file; do
                    case "$file" in
                        settings_system.xml|settings_global.xml)
                            sync_power_profile
                            ;;
                    esac
                done
            fi
            sleep 3
        done
    fi
) &

exit 0
