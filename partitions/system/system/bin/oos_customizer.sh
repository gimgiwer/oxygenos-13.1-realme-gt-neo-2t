#!/system/bin/sh
# ============================================================================
# OxygenOS 13.1 Customizer — Native Settings Feature Orchestrator (RMX3357 / MT6893)
# Runs after sys.boot_completed=1.
# Implements First-Boot Idempotency: user settings are never overwritten.
# Location: /system/bin/oos_customizer.sh (mode 0755, u:object_r:neocore_init_exec:s0)
# ============================================================================
NEOCORE_DIR="/data/neocore"
mkdir -p "$NEOCORE_DIR" 2>/dev/null || true

LOG="${NEOCORE_DIR}/oos_customizer.log"
[ -f "$LOG" ] && mv "$LOG" "${LOG}.old" 2>/dev/null || true
exec > "$LOG" 2>&1
echo "=== oos_customizer start: $(date) ==="

flag_exists() {
    [ -f "${NEOCORE_DIR}/$1" ] || [ -f "/data/system/$1" ]
}

mark_flag() {
    touch "${NEOCORE_DIR}/$1" 2>/dev/null || true
    chmod 0644 "${NEOCORE_DIR}/$1" 2>/dev/null || true
}

FLAG_DISPLAY="oos_display_init_done"
FLAG_MULTIUSER="oos_multiuser_init_done"
FLAG_NETWORK="oos_network_init_done"
FLAG_SYSTEMUI="oos_systemui_init_done"
FLAG_DIALER="oos_dialer_init_done"
FLAG_SOUND="oos_sound_init_done"
FLAG_AOD="oos_aod_seed_done"
FLAG_LSPD="oos_lspd_seed_done"
FLAG_SUW_CAPTIVE=".suw_captive_restored"
FLAG_RRO="oos_rro_init_done"
FLAG_BLUR="oos_blur_init_done"
FLAG_LAUNCHER_SWIPE="oos_launcher_swipe_init_done"

# ----------------------------------------------------------------------------
# 1.1. LSPOSED / VECTOR CONFIGURATION PRE-SEEDING (CLEAN BOOT FAILSAFE)
# ----------------------------------------------------------------------------
LSPD_CONFIG_DIR="/data/adb/lspd/config"
LSPD_CONFIG_DB="${LSPD_CONFIG_DIR}/modules_config.db"
SEED_LSPD_DB="/system_ext/etc/ksu/modules_config.db"

if ! flag_exists "$FLAG_LSPD"; then
    if [ ! -f "$LSPD_CONFIG_DB" ] && [ -f "$SEED_LSPD_DB" ]; then
        echo "[+] First boot: pre-seeding Vector / LSPosed modules_config.db..."
        mkdir -p "$LSPD_CONFIG_DIR" 2>/dev/null || true
        cp -f "$SEED_LSPD_DB" "$LSPD_CONFIG_DB"
        chmod 0755 /data/adb/lspd "$LSPD_CONFIG_DIR" 2>/dev/null || true
        chmod 0600 "$LSPD_CONFIG_DB" 2>/dev/null || true
        chown -R root:root /data/adb/lspd 2>/dev/null || true
    fi
    mark_flag "$FLAG_LSPD"
fi

# ----------------------------------------------------------------------------
# 2. ДИСПЛЕЙ: 120 ГЦ И DC DIMMING ПО УМОЛЧАНИЮ (БЕЗ ЖЁСТКОГО ЗАЖИМА)
# ----------------------------------------------------------------------------
if ! flag_exists "$FLAG_DISPLAY"; then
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
    mark_flag "$FLAG_DISPLAY"
else
    echo "[*] Display refresh rate and DC Dimming state preserved from user settings."
fi

# ----------------------------------------------------------------------------
# 3. МНОГОПОЛЬЗОВАТЕЛЬСКИЙ РЕЖИМ (ПЕРВИЧНАЯ ИНИЦИАЛИЗАЦИЯ)
# ----------------------------------------------------------------------------
# Graceful non-intrusive fallback: respect user overrides if set via persist.*
if [ "$(getprop persist.sys.disable_multiuser 2>/dev/null)" = "1" ]; then
    setprop fw.show_multiuserui 0
else
    setprop fw.show_multiuserui 1
fi

_custom_limit=$(getprop persist.fw.max_users 2>/dev/null)
if [ -n "$_custom_limit" ]; then
    setprop fw.max_users "$_custom_limit"
else
    _cur_max=$(getprop fw.max_users 2>/dev/null)
    [ -z "$_cur_max" ] || [ "$_cur_max" -lt 10 ] && setprop fw.max_users 10
fi

if ! flag_exists "$FLAG_MULTIUSER"; then
    echo "[+] First boot: enabling Multi-user UI and Guest user..."
    setprop persist.sys.assert.panic.multi.user.entrance true
    settings put global guest_user_enabled 1
    settings put global multiuser_enabled 1
    mark_flag "$FLAG_MULTIUSER"
fi

# ----------------------------------------------------------------------------
# 4. ДЕКЛАРАТИВНЫЕ APP FEATURES И APP CLONER (БЕЗ ДИНАМИЧЕСКИХ ХАКОВ)
# ----------------------------------------------------------------------------
# Все разрешения и правила App Cloner объявлены статически в системном образе:
# - /system_ext/oplus/sys_multi_app_config.xml (<item name="*" />)
# - /system_ext/etc/permissions/oplus_feature_multiapp.xml
# - /my_stock/etc/extension/com.oplus.app-features.xml

# ----------------------------------------------------------------------------
# 6. СЕТЬ, 5G NR, VOWIFI И VOLTE (С СОХРАНЕНИЕНИЕМ ВЫБОРА ПОЛЬЗОВАТЕЛЯ)
# ----------------------------------------------------------------------------
if ! flag_exists "$FLAG_NETWORK"; then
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

    # Disable captive portal interception during initial Setup Wizard
    settings put global captive_portal_mode 0
    settings put global captive_portal_detection_enabled 0
    mark_flag "$FLAG_NETWORK"
else
    echo "[*] Network & IMS settings preserved from user configuration."
fi

# Restore captive portal detection once Setup Wizard completes (device_provisioned=1)
if ! flag_exists "$FLAG_SUW_CAPTIVE"; then
    if [ "$(settings get global device_provisioned 2>/dev/null)" = "1" ]; then
        echo "[+] Setup Wizard completed: restoring captive portal detection..."
        settings put global captive_portal_mode 1
        settings put global captive_portal_detection_enabled 1
        mark_flag "$FLAG_SUW_CAPTIVE"
    fi
fi

# ----------------------------------------------------------------------------
# 7. БЫСТРЫЙ ЗАПУСК И СИСТЕМНЫЙ ИНТЕРФЕЙС (ПЕРВЫЙ ЗАПУСК)
# ----------------------------------------------------------------------------
if ! flag_exists "$FLAG_SYSTEMUI"; then
    echo "[+] First boot: configuring Quick Launch and System UI defaults..."
    settings put secure oplus_fingerprint_quick_launch_switch 1
    settings put secure quick_launch_enable 1
    settings put secure clock_seconds 1
    settings put secure status_bar_clock_seconds 1
    settings put system time_format_seconds 1
    settings put system show_network_speed 0
    settings put secure icon_blacklist "vowifi,networkspeed,volte"
    settings put system display_battery_style 0
    settings put system display_power_percent 2
    settings put system haptic_feedback_enabled 1
    settings put secure gesture_side_back_vibrate_enable 1
    settings put global enable_non_resizable_multi_window 1
    settings put global enable_freeform_support 1
    settings put global force_resizable_activities 1
    settings put global stay_on_while_plugged_in 0
    settings put global development_settings_enabled 1
    # Smart Sidebar Defaults: User Agreement Accepted & Smart Features Enabled
    settings put secure sidebar_declaration 1
    settings put secure sidebar_recommend_declaration 1
    settings put secure file_declaration 1
    settings put secure edge_panel_dynamic_function 1
    settings put secure edge_panel_toggle 1
    settings put secure edge_panel_overlay_show_recent 1

    # Smart Sidebar Tools Permissions & Integrated App Mapping
    pm grant com.oplus.screenrecorder android.permission.RECORD_AUDIO 2>/dev/null || true
    pm grant com.oplus.screenrecorder android.permission.CAMERA 2>/dev/null || true
    appops set com.oplus.screenrecorder SYSTEM_ALERT_WINDOW allow 2>/dev/null || true
    pm grant com.oneplus.soundrecorder android.permission.READ_MEDIA_AUDIO 2>/dev/null || true
    pm grant com.oneplus.soundrecorder android.permission.READ_MEDIA_IMAGES 2>/dev/null || true
    pm grant com.oneplus.soundrecorder android.permission.POST_NOTIFICATIONS 2>/dev/null || true

    SIDEBAR_DIR="/data/data/com.coloros.smartsidebar/files/edge_panel"
    if [ ! -f "$SIDEBAR_DIR/coloros_ep_entry_user.xml" ]; then
        mkdir -p "$SIDEBAR_DIR"
        cat << "EOF_SIDEBAR" > "$SIDEBAR_DIR/coloros_ep_entry_user.xml"
<?xml version="1.0" encoding="utf-8"?>
<resources version="1">
    <list type="normal">
        <item type="0">screen_shot</item>
        <item type="0">screen_record</item>
        <item type="0">quick_notes</item>
        <item type="2">com.oneplus.calculator</item>
        <item type="0">sound_record</item>
        <item type="2">com.coloros.gallery3d</item>
        <item type="2">com.oneplus.filemanager</item>
    </list>
</resources>
EOF_SIDEBAR
        SIDEBAR_UID=$(awk '$1=="com.coloros.smartsidebar" && $2>=10000 {print $2; exit}' /data/system/packages.list 2>/dev/null)
        [ -z "$SIDEBAR_UID" ] && SIDEBAR_UID=$(stat -c '%u' /data/data/com.coloros.smartsidebar 2>/dev/null)
        [ -z "$SIDEBAR_UID" ] && SIDEBAR_UID=10120
        chown -R "${SIDEBAR_UID}:${SIDEBAR_UID}" /data/data/com.coloros.smartsidebar/files 2>/dev/null || true
        chmod -R 770 /data/data/com.coloros.smartsidebar/files 2>/dev/null || true
        chmod 660 "$SIDEBAR_DIR/coloros_ep_entry_user.xml" 2>/dev/null || true
        command -v restorecon >/dev/null 2>&1 && restorecon -DR /data/data/com.coloros.smartsidebar/files 2>/dev/null || true
    fi
    # Google Live Caption (ODI Captions in Volume Dialog), Screen Attention & Face-based Auto-Rotate
    settings put secure odi_captions_volume_ui_enabled 1
    settings put secure odi_captions_enabled 0
    settings put secure live_caption_enabled 0
    settings put secure live_caption_volume_panel_button 1
    settings put secure adaptive_sleep 1
    settings put secure camera_autorotate 1
    settings put secure face_based_rotation_enabled 1
    settings put secure show_rotation_suggestions 1
    device_config put systemui volume_controller_live_caption true 2>/dev/null || true
    device_config put systemui show_live_caption_toggle true 2>/dev/null || true
    device_config put systemui caption_toggle_button 1 2>/dev/null || true
    device_config put device_personalization_services Captions__enable true 2>/dev/null || true
    device_config put device_personalization_services Captions__enable_setting_page true 2>/dev/null || true
    device_config put device_personalization_services Captions__enable_multilang true 2>/dev/null || true
    device_config put device_personalization_services Rotation__enable_face_based_rotation true 2>/dev/null || true
    device_config put device_personalization_services Rotation__enable true 2>/dev/null || true
    device_config put device_personalization_services Rotation__enable_ambient_rotation true 2>/dev/null || true
    device_config put device_personalization_services Rotation__camera_settle_time_ms 300 2>/dev/null || true
    mark_flag "$FLAG_SYSTEMUI"
else
    echo "[*] System UI settings preserved from user configuration."
fi

# One-time RRO overlay cleanup/enablement (guarded by sentinel so user overlay state persists)
if ! flag_exists "$FLAG_RRO"; then
    cmd overlay disable --user 0 com.android.shell:compact_clock 2>/dev/null || true
    mark_flag "$FLAG_RRO"
fi

# ----------------------------------------------------------------------------
# 8. ДИАЛЕР И ПОДСИСТЕМА ТЕЛЕФОНИИ TELECOM (ПЕРВЫЙ ЗАПУСК)
# ----------------------------------------------------------------------------
if ! flag_exists "$FLAG_DIALER"; then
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

    mark_flag "$FLAG_DIALER"
else
    echo "[*] Dialer and Telecom settings preserved from user configuration."
fi

# Ensure Athena process management is enabled for System Launcher
pm enable com.oplus.athena 2>/dev/null || true

# ----------------------------------------------------------------------------
# 9. НЕЙТРАЛИЗАЦИЯ ЗАВИСАНИЯ SHUTDOWN_DETECT (OPPORESERVE3 SYMLINK IN POWER_SYNC.RC)
# ----------------------------------------------------------------------------
echo "[+] Disabling buggy shutdown_detect..."
[ -f /proc/shutdown_detect ] && echo 0 > /proc/shutdown_detect 2>/dev/null || true

# ----------------------------------------------------------------------------
# 10. ГЛУШЕНИЕ ОСТАТОЧНЫХ ЛОГГЕРОВ И ТЕЛЕМЕТРИИ (STATIC PROPS & SYSCTLS IN POWER_SYNC.RC / NEOCORE_INIT.SH)
# ----------------------------------------------------------------------------
echo "[+] Suppressing background loggers and telemetry..."
pm disable-user --user 0 com.oplus.statistics.rom 2>/dev/null || true
am force-stop com.oplus.statistics.rom 2>/dev/null || true

for svc in emdlogger connsyslogger mobile_log_d bt_dump wifi_dump lbs_dbg netdiag \
           common_dcs criticallog phoenix_log_manager ood \
           aee_aed aee_aed64 aee_aedv aee_aedv64; do
    stop "$svc" 2>/dev/null || true
done

# 11. ENABLING SURFACEFLINGER WINDOW BLUR & SHADE REAL-TIME BLUR (ONE-TIME DEFAULT)
if ! flag_exists "$FLAG_BLUR"; then
    echo "[+] First boot: enabling SurfaceFlinger window blur and notification shade blur..."
    settings put global disable_window_blurs 0 2>/dev/null || true
    mark_flag "$FLAG_BLUR"
fi

# 12. TELECOM & INCALLUI SYSTEM DIALER OVERRIDE
echo "[+] Ensuring InCallUI is bound as system in-call HUD..."
pm disable com.android.contacts/com.android.contacts.InCallServiceImpl 2>/dev/null || true
telecom set-system-dialer com.android.incallui/com.android.incallui.OplusInCallServiceImpl 2>/dev/null || true

# 13. SOUND & RINGER AUDIBLE ENFORCEMENT
if ! flag_exists "$FLAG_SOUND"; then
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
    mark_flag "$FLAG_SOUND"
else
    echo "[*] Sound and ringer settings preserved from user configuration."
fi

# ----------------------------------------------------------------------------
# 14. ДОМАШНИЙ ЭКРАН: СВАЙП ВНИЗ -> ШТОРКА УВЕДОМЛЕНИЙ (ОДНОКРАТНЫЙ ДЕФОЛТ)
# ----------------------------------------------------------------------------
# Explicitly disable debloated Search packages across all users
for search_pkg in com.oppo.quicksearchbox com.heytap.quicksearchbox; do
    pm disable-user --user 0 "$search_pkg" 2>/dev/null || true
done

if ! flag_exists "$FLAG_LAUNCHER_SWIPE"; then
    echo "[+] First boot: setting Notification Center (6) default for launcher swipe-down gesture..."
    settings put secure launcher_slide_search_disable 1 2>/dev/null || true
    settings put system launcher_slide_down_type 6 2>/dev/null || true
    settings put secure launcher_slide_down_type 6 2>/dev/null || true
    settings put system launcher_slide_down_type_simple 6 2>/dev/null || true
    settings put secure launcher_slide_down_type_simple 6 2>/dev/null || true

    LAUNCHER_UID=$(dumpsys package com.android.launcher 2>/dev/null | awk -F'=' '/userId=/{print $2; exit}' | tr -d ' ' || echo 10147)
    if [ -z "$LAUNCHER_UID" ] || [ "$LAUNCHER_UID" -lt 10000 ] 2>/dev/null; then
        LAUNCHER_UID=10147
    fi

    for BASE_DIR in "/data/user/0" "/data/data" "/data/user_de/0"; do
        PREF_DIR="${BASE_DIR}/com.android.launcher/shared_prefs"
        PREF_LAUNCHER="${PREF_DIR}/com.android.launcher_unique_shared_prefs.xml"

        mkdir -p "$PREF_DIR" 2>/dev/null || true
        chmod 0770 "$PREF_DIR" 2>/dev/null || true
        chown "${LAUNCHER_UID}:${LAUNCHER_UID}" "$PREF_DIR" 2>/dev/null || true

        if [ ! -f "$PREF_LAUNCHER" ]; then
            echo "[+] Pre-seeding clean launcher shared_prefs with swipe-down = Notification Center (6) in ${BASE_DIR}..."
            cat << 'EOF' > "$PREF_LAUNCHER"
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <int name="launcher_slide_down_type" value="6" />
    <int name="launcher_slide_down_type_simple" value="6" />
</map>
EOF
            chown "${LAUNCHER_UID}:${LAUNCHER_UID}" "$PREF_LAUNCHER" 2>/dev/null || true
            chmod 0660 "$PREF_LAUNCHER" 2>/dev/null || true
        else
            if ! grep -q "launcher_slide_down_type" "$PREF_LAUNCHER"; then
                echo "[+] Injecting swipe-down = Notification Center (6) into existing launcher prefs in ${BASE_DIR}..."
                sed -i 's|</map>|    <int name="launcher_slide_down_type" value="6" />\n    <int name="launcher_slide_down_type_simple" value="6" />\n</map>|' "$PREF_LAUNCHER"
                chown "${LAUNCHER_UID}:${LAUNCHER_UID}" "$PREF_LAUNCHER" 2>/dev/null || true
                chmod 0660 "$PREF_LAUNCHER" 2>/dev/null || true
            fi
        fi
        chown -R "${LAUNCHER_UID}:${LAUNCHER_UID}" "${BASE_DIR}/com.android.launcher" 2>/dev/null || true
        if command -v restorecon >/dev/null 2>&1; then
            restorecon -DR "${BASE_DIR}/com.android.launcher" 2>/dev/null || true
        fi
    done

    mark_flag "$FLAG_LAUNCHER_SWIPE"
else
    echo "[*] Launcher swipe-down gesture preserved from user configuration."
fi

# ----------------------------------------------------------------------------
# 15. OFFLINE AOD 30 STOCK CHINESE THEMES PERSISTENCE
# ----------------------------------------------------------------------------
SEED_AOD="/system_ext/etc/aod_seed/0"
TARGET_AOD_DIR="/data/user/0/com.oplus.aod/databases"
TARGET_AOD_DB="${TARGET_AOD_DIR}/0"

if ! flag_exists "$FLAG_AOD"; then
    if [ -f "$SEED_AOD" ]; then
        echo "[+] First boot: provisioning offline AOD 30 stock Chinese themes..."
        AOD_UID=""
        for i in $(seq 1 30); do
            AOD_UID=$(pm list packages -U com.oplus.aod 2>/dev/null | grep -E '^package:com\.oplus\.aod ' | awk -F'uid:' '{print $2}' | tr -d ' ')
            [ -z "$AOD_UID" ] && AOD_UID=$(dumpsys package com.oplus.aod 2>/dev/null | awk -F'=' '/userId=/{print $2; exit}' | tr -d ' ')
            if [ -n "$AOD_UID" ] && [ "$AOD_UID" -ge 10000 ] 2>/dev/null && [ -d "/data/user/0/com.oplus.aod" ]; then
                break
            fi
            sleep 1
        done

        if [ -n "$AOD_UID" ] && [ "$AOD_UID" -ge 10000 ] 2>/dev/null && [ -d "/data/user/0/com.oplus.aod" ]; then
            am force-stop com.oplus.aod 2>/dev/null || true
            mkdir -p "$TARGET_AOD_DIR" 2>/dev/null || true
            rm -f "${TARGET_AOD_DB}-wal" "${TARGET_AOD_DB}-shm" "${TARGET_AOD_DB}-journal" 2>/dev/null || true
            cp -f "$SEED_AOD" "$TARGET_AOD_DB"
            chmod 0660 "$TARGET_AOD_DB"
            chmod 0770 "$TARGET_AOD_DIR" 2>/dev/null || true
            chown -R "${AOD_UID}:${AOD_UID}" "/data/user/0/com.oplus.aod" 2>/dev/null || true
            restorecon -FDR "/data/user/0/com.oplus.aod/databases" 2>/dev/null || true
            mark_flag "$FLAG_AOD"
            echo "[+] Successfully provisioned AOD stock themes DB (UID=${AOD_UID}) to ${TARGET_AOD_DB}"
        else
            echo "[-] Warning: com.oplus.aod directory or UID not ready; deferring AOD seed provisioning"
        fi
    fi
else
    echo "[*] AOD theme database preserved from user configuration."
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
