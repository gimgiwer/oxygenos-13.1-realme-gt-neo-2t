#!/system/bin/sh
# ============================================================================
# OOS14 Customizer — Native Settings Feature Orchestrator (RMX3357 / MT6893)
# Runs after sys.boot_completed=1.
# Implements First-Boot Idempotency: user settings are never overwritten.
# Location: /system/bin/oos_customizer.sh (mode 0755, u:object_r:system_file:s0)
# ============================================================================
LOG=/data/local/tmp/oos_customizer.log
[ -f "$LOG" ] && mv "$LOG" "${LOG}.old" 2>/dev/null || true
exec > "$LOG" 2>&1
echo "=== oos_customizer start: $(date) ==="

FLAG_DISPLAY="/data/system/oos_display_init_done"
FLAG_DARKMODE="/data/system/oos_darkmode_init_done"
FLAG_MULTIUSER="/data/system/oos_multiuser_init_done"
FLAG_NETWORK="/data/system/oos_network_init_done"
FLAG_SYSTEMUI="/data/system/oos_systemui_init_done"
FLAG_DIALER="/data/system/oos_dialer_init_done"
FLAG_SOUND="/data/system/oos_sound_init_done"



# ----------------------------------------------------------------------------
# 2. ДИСПЛЕЙ: 120 ГЦ И DC DIMMING ПО УМОЛЧАНИЮ (БЕЗ ЖЁСТКОГО ЗАЖИМА)
# ----------------------------------------------------------------------------
if [ ! -f "$FLAG_DISPLAY" ]; then
    echo "[+] First boot: enabling 120Hz display & DC Dimming by default..."
    settings put system peak_refresh_rate 120.00001
    settings delete system min_refresh_rate 2>/dev/null || true
    settings put secure refresh_rate_mode 2
    settings put secure oplus_customize_screen_refresh_rate 3
    settings put secure display_dc_settings_switch 1
    settings put system low_power_dc_dimming 1
    settings put system oplus_dc_dimming 1
    settings put secure osie_video_display_switch 1
    settings put system hdr_video_highlight_mode 1
    touch "$FLAG_DISPLAY"
    chmod 0644 "$FLAG_DISPLAY"
else
    echo "[*] Display refresh rate and DC Dimming state preserved from user settings."
    settings delete system min_refresh_rate 2>/dev/null || true
fi

# ----------------------------------------------------------------------------
# 3. МНОГОПОЛЬЗОВАТЕЛЬСКИЙ РЕЖИМ (ПЕРВИЧНАЯ ИНИЦИАЛИЗАЦИЯ)
# ----------------------------------------------------------------------------
setprop fw.show_multiuserui 1
setprop fw.max_users 5
if [ ! -f "$FLAG_MULTIUSER" ]; then
    echo "[+] First boot: enabling Multi-user UI and Guest user..."
    setprop persist.sys.assert.panic.multi.user.entrance true
    settings put global guest_user_enabled 1
    settings put global multiuser_enabled 1
    touch "$FLAG_MULTIUSER"
    chmod 0644 "$FLAG_MULTIUSER"
fi

# ----------------------------------------------------------------------------
# 4. ДЕКЛАРАТИВНЫЕ APP FEATURES И APP CLONER (БЕЗ ДИНАМИЧЕСКИХ ХАКОВ)
# ----------------------------------------------------------------------------
# Все разрешения и правила App Cloner объявлены статически в системном образе:
# - /system_ext/oplus/sys_multi_app_config.xml (<item name="*" />)
# - /system_ext/etc/permissions/oplus_feature_multiapp.xml
# - /my_stock/etc/extension/com.oplus.app-features.xml

# ----------------------------------------------------------------------------
# 6. СЕТЬ, 5G NR, VOWIFI И VOLTE (С СОХРАНЕНИЕМ ВЫБОРА ПОЛЬЗОВАТЕЛЯ)
# ----------------------------------------------------------------------------
if [ ! -f "$FLAG_NETWORK" ]; then
    echo "[+] First boot: configuring 5G NR and IMS toggles..."
    settings put global oplus_customize_5g_test_version 1
    settings put global preferred_network_mode 33
    settings put global preferred_network_mode1 33
    settings put global preferred_network_mode2 33
    settings put global oplus_customize_user_preferred_network_mode1 33
    settings put global oplus_customize_user_preferred_network_mode2 33

    settings put global wfc_ims_enabled 1
    settings put global wfc_ims_enabled0 1
    settings put global wfc_ims_enabled1 1
    settings put global wfc_ims_mode0 2
    settings put global wfc_ims_mode1 2
    settings put global wfc_ims_roaming_enabled0 1
    settings put global wfc_ims_roaming_enabled1 1
    settings put global volte_vt_enabled 1
    settings put global volte_vt_enabled0 1
    settings put global volte_vt_enabled1 1
    touch "$FLAG_NETWORK"
    chmod 0644 "$FLAG_NETWORK"
else
    echo "[*] Network & IMS settings preserved from user configuration."
fi
# ----------------------------------------------------------------------------
# 7. БЫСТРЫЙ ЗАПУСК И СИСТЕМНЫЙ ИНТЕРФЕЙС (ПЕРВЫЙ ЗАПУСК)
# ----------------------------------------------------------------------------
if [ ! -f "$FLAG_SYSTEMUI" ]; then
    echo "[+] First boot: configuring Quick Launch and System UI defaults..."
    settings put secure oplus_fingerprint_quick_launch_switch 1
    settings put secure quick_launch_enable 1
    settings put secure clock_seconds 1
    settings put secure status_bar_clock_seconds 1
    settings put system time_format_seconds 1
    settings put system show_network_speed 0
    settings put secure icon_blacklist "vowifi,show_network_speed,volte"
    settings put system display_battery_style 0
    settings put system display_power_percent 2
    settings put system haptic_feedback_enabled 1
    settings put secure gesture_side_back_vibrate_enable 1
    settings put global enable_non_resizable_multi_window 1
    settings put global stay_on_while_plugged_in 0
    settings put global development_settings_enabled 1
    settings put system volume_steps_music 30
    touch "$FLAG_SYSTEMUI"
    chmod 0644 "$FLAG_SYSTEMUI"
else
    echo "[*] System UI settings preserved from user configuration."
fi

# ----------------------------------------------------------------------------
# 8. ДИАЛЕР И ПОДСИСТЕМА ТЕЛЕФОНИИ TELECOM (ПЕРВЫЙ ЗАПУСК)
# ----------------------------------------------------------------------------
if [ ! -f "$FLAG_DIALER" ]; then
    echo "[+] First boot: configuring default dialer and Telecom role..."
    cmd role add-role-holder --user 0 android.app.role.DIALER com.android.contacts 2>/dev/null || true
    cmd role add-role-holder --user 0 android.app.role.SMS com.android.mms 2>/dev/null || true
    cmd role add-role-holder --user 0 android.app.role.BROWSER org.mozilla.firefox 2>/dev/null || true
    telecom set-default-dialer com.android.contacts 2>/dev/null || true
    pm disable com.android.contacts/com.android.contacts.InCallServiceImpl 2>/dev/null || true
    telecom set-system-dialer com.android.incallui/com.android.incallui.OplusInCallServiceImpl 2>/dev/null || true
    telecom set-user-selected-outgoing-phone-account com.android.phone/com.android.services.telephony.TelephonyConnectionService 1 0 2>/dev/null || true

    for perm in android.permission.READ_CONTACTS android.permission.WRITE_CONTACTS \
                android.permission.READ_CALL_LOG android.permission.WRITE_CALL_LOG \
                android.permission.READ_PHONE_STATE android.permission.CALL_PHONE \
                android.permission.READ_PHONE_NUMBERS android.permission.READ_SMS \
                android.permission.RECEIVE_SMS android.permission.SEND_SMS \
                android.permission.RECEIVE_MMS android.permission.RECEIVE_WAP_PUSH \
                android.permission.CAMERA android.permission.GET_ACCOUNTS \
                android.permission.POST_NOTIFICATIONS android.permission.READ_EXTERNAL_STORAGE \
                android.permission.WRITE_EXTERNAL_STORAGE android.permission.READ_MEDIA_AUDIO \
                android.permission.READ_MEDIA_IMAGES android.permission.READ_MEDIA_VIDEO \
                android.permission.BLUETOOTH_CONNECT com.android.voicemail.permission.ADD_VOICEMAIL; do
        pm grant com.android.contacts "$perm" 2>/dev/null || true
    done

    for perm in android.permission.READ_CONTACTS android.permission.WRITE_CONTACTS \
                android.permission.READ_CALL_LOG android.permission.WRITE_CALL_LOG \
                android.permission.READ_PHONE_STATE android.permission.CALL_PHONE \
                android.permission.PROCESS_OUTGOING_CALLS android.permission.RECORD_AUDIO \
                android.permission.ACCESS_FINE_LOCATION android.permission.ACCESS_COARSE_LOCATION \
                android.permission.BLUETOOTH_CONNECT android.permission.BLUETOOTH_SCAN \
                android.permission.CAMERA android.permission.POST_NOTIFICATIONS \
                android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE \
                android.permission.READ_SMS android.permission.RECEIVE_SMS android.permission.SEND_SMS; do
        pm grant com.android.incallui "$perm" 2>/dev/null || true
    done

    for perm in android.permission.READ_SMS android.permission.RECEIVE_SMS \
                android.permission.SEND_SMS android.permission.RECEIVE_MMS \
                android.permission.RECEIVE_WAP_PUSH android.permission.READ_PHONE_STATE \
                android.permission.READ_CONTACTS android.permission.WRITE_CONTACTS \
                android.permission.POST_NOTIFICATIONS android.permission.READ_EXTERNAL_STORAGE \
                android.permission.WRITE_EXTERNAL_STORAGE android.permission.CALL_PHONE; do
        pm grant com.android.mms "$perm" 2>/dev/null || true
    done

    touch "$FLAG_DIALER"
    chmod 0644 "$FLAG_DIALER"
else
    echo "[*] Dialer and Telecom settings preserved from user configuration."
fi

# Ensure Athena process management is enabled for System Launcher
pm enable com.oplus.athena 2>/dev/null || true

# ----------------------------------------------------------------------------
# 9. НЕЙТРАЛИЗАЦИЯ ЗАВИСАНИЯ SHUTDOWN_DETECT И ФИКС OPPORESERVE3
# ----------------------------------------------------------------------------
echo "[+] Disabling buggy shutdown_detect and ensuring opporeserve3 node..."
[ ! -e /dev/block/by-name/opporeserve3 ] && ln -sf /dev/block/by-name/oplusreserve3 /dev/block/by-name/opporeserve3 2>/dev/null || true
[ -f /proc/shutdown_detect ] && echo 0 > /proc/shutdown_detect 2>/dev/null || true

# ----------------------------------------------------------------------------
# 10. ГЛУШЕНИЕ ОСТАТОЧНЫХ ЛОГГЕРОВ, ТЕЛЕМЕТРИИ И NEOCORE ОПТИМИЗАЦИИ
# ----------------------------------------------------------------------------
echo "[+] Suppressing background loggers, telemetry and applying NeoCore optimizations..."
setprop persist.sys.hans.enable false
setprop sys.hans.enable false
setprop persist.vendor.aee.log.status 0
setprop persist.sys.dcs.enable false
pm disable-user --user 0 com.oplus.statistics.rom 2>/dev/null || true
am force-stop com.oplus.statistics.rom 2>/dev/null || true
setprop persist.sys.assert.panic false

for svc in emdlogger connsyslogger mobile_log_d bt_dump wifi_dump lbs_dbg netdiag \
           common_dcs criticallog phoenix_log_manager ood \
           aee_aed aee_aed64 aee_aedv aee_aedv64; do
    stop "$svc" 2>/dev/null || true
done

# VFS Security Hardening & UFS 3.1 I/O tuning
[ -w /proc/sys/fs/protected_symlinks ] && echo 1 > /proc/sys/fs/protected_symlinks 2>/dev/null || true
[ -w /proc/sys/fs/protected_hardlinks ] && echo 1 > /proc/sys/fs/protected_hardlinks 2>/dev/null || true
[ -w /proc/sys/fs/protected_fifos ] && echo 2 > /proc/sys/fs/protected_fifos 2>/dev/null || true
[ -w /proc/sys/fs/protected_regular ] && echo 2 > /proc/sys/fs/protected_regular 2>/dev/null || true

for dev in /sys/block/sd*; do
    if [ -d "$dev/queue" ]; then
        echo 256 > "$dev/queue/nr_requests" 2>/dev/null || true
        echo 256 > "$dev/queue/read_ahead_kb" 2>/dev/null || true
        echo 1 > "$dev/queue/rq_affinity" 2>/dev/null || true
        echo 0 > "$dev/queue/nomerges" 2>/dev/null || true
        echo 0 > "$dev/queue/add_random" 2>/dev/null || true
    fi
done

# TCP Anti-Jitter and VM Tuning (VM managed by power_sync.rc / neocore_init.sh)
[ -w /proc/sys/net/ipv4/tcp_ecn ] && echo 2 > /proc/sys/net/ipv4/tcp_ecn 2>/dev/null || true
[ -w /proc/sys/net/ipv4/tcp_slow_start_after_idle ] && echo 0 > /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null || true
[ -w /proc/sys/net/ipv4/tcp_autocorking ] && echo 0 > /proc/sys/net/ipv4/tcp_autocorking 2>/dev/null || true
[ -w /proc/sys/net/ipv4/tcp_fastopen ] && echo 3 > /proc/sys/net/ipv4/tcp_fastopen 2>/dev/null || true

# 11. ENABLING SURFACEFLINGER WINDOW BLUR & SHADE REAL-TIME BLUR
echo "[+] Enabling SurfaceFlinger window blur and notification shade blur..."
settings put global disable_window_blurs 0 2>/dev/null || true


# 12. TELECOM & INCALLUI SYSTEM DIALER OVERRIDE
echo "[+] Ensuring InCallUI is bound as system in-call HUD..."
pm disable com.android.contacts/com.android.contacts.InCallServiceImpl 2>/dev/null || true
telecom set-system-dialer com.android.incallui/com.android.incallui.OplusInCallServiceImpl 2>/dev/null || true

# 13. SOUND & RINGER AUDIBLE ENFORCEMENT
if [ ! -f "$FLAG_SOUND" ]; then
    echo "[+] First boot: ensuring audible ringer defaults..."
    cmd notification set_dnd off 2>/dev/null || true
    settings put global zen_mode 0 2>/dev/null || true
    settings put global mode_ringer 2 2>/dev/null || true
    settings put system oplus_mode_ringer 2 2>/dev/null || true
    settings put system volume_ring 8 2>/dev/null || true
    settings put system volume_ring_speaker 8 2>/dev/null || true
    settings put system volume_music 10 2>/dev/null || true
    settings put system volume_voice 4 2>/dev/null || true
    settings put system volume_notification 8 2>/dev/null || true
    settings put system volume_alarm 8 2>/dev/null || true
    settings put system volume_system 7 2>/dev/null || true
    touch "$FLAG_SOUND"
    chmod 0644 "$FLAG_SOUND"
else
    echo "[*] Sound and ringer settings preserved from user configuration."
fi
echo "=== oos_customizer completed successfully ==="

# Dynamic 50% zRAM Initialization (LZ4, zero disk swap)
if [ -b /dev/block/zram0 ] && ! grep -q zram0 /proc/swaps; then
    echo "[+] Initializing zRAM with LZ4 compression at 50% physical RAM..."
    MEM_TOTAL_KB=$(awk '/MemTotal/ {print $2}' /proc/meminfo 2>/dev/null || echo 12000000)
    ZRAM_SIZE_MB=$(( MEM_TOTAL_KB / 2 / 1024 ))
    echo lz4 > /sys/block/zram0/comp_algorithm 2>/dev/null || true
    echo "${ZRAM_SIZE_MB}M" > /sys/block/zram0/disksize 2>/dev/null || true
    mkswap /dev/block/zram0 >/dev/null 2>&1 || true
    swapon /dev/block/zram0 -p 32758 >/dev/null 2>&1 || true
fi
