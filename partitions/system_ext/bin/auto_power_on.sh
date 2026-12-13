#!/system/bin/sh
# ==============================================================================
# Auto-Power-On on Charger Daemon (Stock Realme UI / ColorOS Behavior)
# Target: Realme GT Neo 2T (RMX3357 / MediaTek MT6893)
# Hardened against low-voltage bootloops and weak charger brownouts
# ==============================================================================

# Safe operating thresholds:
# 1. MIN_CAPACITY: 5% (3% leaves <50mAh buffer before emergency 1% shutdown)
# 2. MIN_VOLTAGE: 3750 mV (Under 1.5A charge current, V_bat has ~150-200mV IR drop;
#    3750mV measured ensures true open-circuit V_OCV >= 3550mV, preventing
#    transient boot-spikes (2.5A) from triggering MT6359 UVLO/DLPT shutdown at 3400mV).
MIN_CAPACITY=5
MIN_VOLTAGE=3750

CONFIRM_COUNT=0
REQUIRED_CONFIRMS=2

# Loop until safe battery threshold is reached, then automatically boot to normal OS
while true; do
    cap=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null)
    volt=$(cat /sys/class/power_supply/battery/voltage_now 2>/dev/null)
    status=$(cat /sys/class/power_supply/battery/status 2>/dev/null)
    [ -n "$volt" ] && [ "$volt" -gt 100000 ] && volt=$((volt / 1000))

    # Do not auto-boot if charger was disconnected
    if [ "$status" != "Charging" ] && [ "$status" != "Full" ]; then
        CONFIRM_COUNT=0
        sleep 3
        continue
    fi

    # Require BOTH capacity >= 5% AND voltage >= 3750mV (or capacity >= 8% if voltage unreadable)
    is_safe=0
    if [ -n "$cap" ] && [ "$cap" -ge "$MIN_CAPACITY" ]; then
        if [ -n "$volt" ]; then
            [ "$volt" -ge "$MIN_VOLTAGE" ] && is_safe=1
        elif [ "$cap" -ge 8 ]; then
            is_safe=1
        fi
    fi

    if [ "$is_safe" -eq 1 ]; then
        CONFIRM_COUNT=$((CONFIRM_COUNT + 1))
        if [ "$CONFIRM_COUNT" -ge "$REQUIRED_CONFIRMS" ]; then
            # Display the charging animation briefly (3 seconds) so user sees status, then transition to warm boot
            sleep 3
            setprop sys.neocore.charger_boot 1
            sleep 5
            # Fallback to full reboot only if native warm-boot transition did not exit charger mode
            if [ "$(getprop ro.bootmode 2>/dev/null)" = "charger" ] && [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ]; then
                setprop sys.powerctl reboot
                /system/bin/reboot
            fi
            exit 0
        fi
    else
        CONFIRM_COUNT=0
    fi

    sleep 3
done
