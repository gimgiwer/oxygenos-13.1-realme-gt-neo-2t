#!/usr/bin/env bash
# ==============================================================================
# OxygenOS 13.1 Deep Debloat & System Apps Removability Integrator
# Device: Realme GT Neo 2T (RMX3357 / MT6893)
# ==============================================================================
set -euo pipefail

BASE="/mnt/data/port-oxygenos13-rmx3357/extracted_partitions"

echo "=== [1/5] Удаление отладочных бинарников MTK и телеметрии OPlus ==="

# 1.1. Бинарники MTK loggers
rm -f "${BASE}/system_ext_extracted/bin/emdlogger" \
      "${BASE}/system_ext_extracted/bin/mdlogger" \
      "${BASE}/system_ext_extracted/lib64/libmdloggerrecycle.so" \
      "${BASE}/system_ext_extracted/lib/libmdloggerrecycle.so" \
      "${BASE}/system_extracted/system/bin/connsyslogger" \
      "${BASE}/system_extracted/system/bin/mobile_log_d" \
      "${BASE}/system_extracted/system/bin/netdiag" \
      "${BASE}/system_extracted/system/bin/lbs_dbg"

# 1.2. Бинарники AEE (MTK crash dumps)
rm -f "${BASE}/system_ext_extracted/bin/aee" \
      "${BASE}/system_ext_extracted/bin/aee_aed" \
      "${BASE}/system_ext_extracted/bin/aee_aed64" \
      "${BASE}/system_ext_extracted/bin/aee_aed64_v2" \
      "${BASE}/system_ext_extracted/bin/aee_core_forwarder" \
      "${BASE}/system_ext_extracted/bin/aee_core_forwarder_v2" \
      "${BASE}/system_ext_extracted/bin/aee_dumpstate" \
      "${BASE}/system_ext_extracted/bin/aee_dumpstate_v2" \
      "${BASE}/system_ext_extracted/bin/aee_v2" \
      "${BASE}/system_ext_extracted/bin/aeedb" \
      "${BASE}/system_ext_extracted/bin/aeedb_v2"

# 1.3. Бинарники и библиотеки трекеров OPlus
rm -f "${BASE}/system_ext_extracted/bin/common_dcs" \
      "${BASE}/system_ext_extracted/lib64/libcommon_dcs_service.so" \
      "${BASE}/system_ext_extracted/lib/libcommon_dcs_service.so" \
      "${BASE}/system_ext_extracted/bin/criticallog" \
      "${BASE}/system_ext_extracted/lib64/oplusex/libcriticallogex.so" \
      "${BASE}/system_ext_extracted/lib/oplusex/libcriticallogex.so" \
      "${BASE}/system_ext_extracted/bin/phoenix_log_manager" \
      "${BASE}/system_ext_extracted/bin/phoenix_log_native_helper.sh" \
      "${BASE}/system_ext_extracted/lib64/libphoenix_jni.so" \
      "${BASE}/system_ext_extracted/lib64/libphoenix_native.so" \
      "${BASE}/system_ext_extracted/bin/oplus_theia" \
      "${BASE}/system_ext_extracted/bin/hephaestus" \
      "${BASE}/system_ext_extracted/bin/bsp_kevent" \
      "${BASE}/system_ext_extracted/bin/oplus_kevent" \
      "${BASE}/system_ext_extracted/bin/ood"

echo "=== [2/5] Удаление мусорных APK, китайских сервисов и телеметрии ==="

# 2.1. my_stock_extracted
rm -rf "${BASE}/my_stock_extracted/priv-app/DCS" \
       "${BASE}/my_stock_extracted/priv-app/OplusBootReg" \
       "${BASE}/my_stock_extracted/priv-app/Games" \
       "${BASE}/my_stock_extracted/priv-app/GlobalSearch" \
       "${BASE}/my_stock_extracted/priv-app/HeyCast" \
       "${BASE}/my_stock_extracted/priv-app/HeySynergy" \
       "${BASE}/my_stock_extracted/priv-app/OPSynergy" \
       "${BASE}/my_stock_extracted/priv-app/MDSService" \
       "${BASE}/my_stock_extracted/priv-app/Cota" \
       "${BASE}/my_stock_extracted/priv-app/PlayAutoInstallConfig" \
       "${BASE}/my_stock_extracted/app/COSA" \
       "${BASE}/my_stock_extracted/app/ChildrenSpace" \
       "${BASE}/my_stock_extracted/app/OpenCapabilityService" \
       "${BASE}/my_stock_extracted/app/OplusOperationManual" \
       "${BASE}/my_stock_extracted/app/OPWorkLifeBalance" \
       "${BASE}/my_stock_extracted/app/RomUpdate" \
       "${BASE}/my_stock_extracted/app/SmartSideBar" \
       "${BASE}/my_stock_extracted/app/ViewTalk" \
       "${BASE}/my_stock_extracted/plugin/GamePerformanceOpt"

# 2.2. my_bigball_extracted
rm -rf "${BASE}/my_bigball_extracted/app/AssistantScreen" \
       "${BASE}/my_bigball_extracted/app/Google_AssistantShell" \
       "${BASE}/my_bigball_extracted/app/OplusPhoneActivation" \
       "${BASE}/my_bigball_extracted/priv-app/PlayAutoInstallConfig_OnePlus" \
       "${BASE}/my_bigball_extracted/del-app-pre/Drive_del" \
       "${BASE}/my_bigball_extracted/del-app-pre/YTMusic_del"

# 2.3. my_heytap_extracted
rm -rf "${BASE}/my_heytap_extracted/app/MCS" \
       "${BASE}/my_heytap_extracted/app/InterconnectCollectKit" \
       "${BASE}/my_heytap_extracted/app/ChromePartnerProvider" \
       "${BASE}/my_heytap_extracted/app/EmailPartnerProvider" \
       "${BASE}/my_heytap_extracted/non_overlay/priv-app/GoogleFeedback"

# 2.4. my_region_extracted
rm -rf "${BASE}/my_region_extracted/plugin/LogKitUploadPlugin"

# 2.5. product_extracted
rm -rf "${BASE}/product_extracted/app/com.google.mainline.adservices" \
       "${BASE}/product_extracted/app/com.google.mainline.telemetry"

# 2.6. system_ext_extracted
rm -rf "${BASE}/system_ext_extracted/app/CrashBox" \
       "${BASE}/system_ext_extracted/app/DebugLoggerUI" \
       "${BASE}/system_ext_extracted/app/LogKit" \
       "${BASE}/system_ext_extracted/app/OTrace" \
       "${BASE}/system_ext_extracted/app/Olc" \
       "${BASE}/system_ext_extracted/app/OplusQualityProtect" \
       "${BASE}/system_ext_extracted/app/PostmanService" \
       "${BASE}/system_ext_extracted/app/PowerMonitor" \
       "${BASE}/system_ext_extracted/app/SAUHelper" \
       "${BASE}/system_ext_extracted/app/SystemAppUpdateService" \
       "${BASE}/system_ext_extracted/app/BTtestmode" \
       "${BASE}/system_ext_extracted/app/LFEHer" \
       "${BASE}/system_ext_extracted/priv-app/DeepThinker" \
       "${BASE}/system_ext_extracted/priv-app/OcloudApp" \
       "${BASE}/system_ext_extracted/priv-app/StdID" \
       "${BASE}/system_ext_extracted/priv-app/TrafficMonitor" \
       "${BASE}/system_ext_extracted/priv-app/SoftsimRedteaBridge"

# 2.7. system_extracted
rm -rf "${BASE}/system_extracted/system/app/EasterEgg" \
       "${BASE}/system_extracted/system/app/Traceur"

echo "=== [3/5] Нейтрализация автозапуска в Init (.rc) файлах ==="

# 3.1. emdlogger
if [ -f "${BASE}/system_ext_extracted/etc/init/emdlogger.rc" ]; then
    sed -i 's/class main/disabled/' "${BASE}/system_ext_extracted/etc/init/emdlogger.rc"
    sed -i 's/start emdlogger/# start emdlogger/' "${BASE}/system_ext_extracted/etc/init/emdlogger.rc"
fi

# 3.2. consyslogger
if [ -f "${BASE}/system_extracted/system/etc/init/consyslogger.rc" ]; then
    sed -i 's/start connsyslogger/# start connsyslogger/' "${BASE}/system_extracted/system/etc/init/consyslogger.rc"
fi

# 3.3. mobile_log_d
if [ -f "${BASE}/system_extracted/system/etc/init/mobile_log_d.rc" ]; then
    sed -i 's/class main/disabled/' "${BASE}/system_extracted/system/etc/init/mobile_log_d.rc"
fi

# 3.4. netdiag
if [ -f "${BASE}/system_extracted/system/etc/init/netdiag.rc" ]; then
    sed -i 's/class main/disabled/' "${BASE}/system_extracted/system/etc/init/netdiag.rc"
fi

# 3.5. common_dcs
if [ -f "${BASE}/system_ext_extracted/etc/init/common_dcs.rc" ]; then
    sed -i 's/class core/disabled/' "${BASE}/system_ext_extracted/etc/init/common_dcs.rc"
fi

# 3.6. criticallog в debuglog_common.rc
if [ -f "${BASE}/system_ext_extracted/etc/init/debuglog_common.rc" ]; then
    sed -i 's/class main/disabled/' "${BASE}/system_ext_extracted/etc/init/debuglog_common.rc"
fi

# 3.7. theia (отключаем сервис, но сохраняем объявление сокета и init-watchdog)
if [ -f "${BASE}/system_ext_extracted/etc/init/self_init_theia.rc" ]; then
    sed -i 's/class late_start/disabled/' "${BASE}/system_ext_extracted/etc/init/self_init_theia.rc"
fi

# 3.8. kevent & bsp_kevent
if [ -f "${BASE}/system_ext_extracted/etc/init/self_init_kevent.rc" ]; then
    sed -i 's/class late_start/disabled/' "${BASE}/system_ext_extracted/etc/init/self_init_kevent.rc"
fi
if [ -f "${BASE}/system_ext_extracted/etc/init/self_init_bsp_kevent.rc" ]; then
    sed -i 's/class late_start/disabled/' "${BASE}/system_ext_extracted/etc/init/self_init_bsp_kevent.rc"
fi

# 3.9. ood
if [ -f "${BASE}/system_ext_extracted/etc/init/ood.rc" ]; then
    sed -i 's/start ood/# start ood/' "${BASE}/system_ext_extracted/etc/init/ood.rc"
fi

echo "=== [4/5] Защита системных утилит от удаления (сохранение возможности отключения) ==="

# 4.1. my_stock applist.txt: фиксируем утилиты как неотключаемые от диска (::false, защита от случайного удаления)
if [ -f "${BASE}/my_stock_extracted/applist/applist.txt" ]; then
    sed -i 's/com.oneplus.calculator:Calculator2.apk::.*/com.oneplus.calculator:Calculator2.apk::false/' "${BASE}/my_stock_extracted/applist/applist.txt"
    sed -i 's/com.oneplus.deskclock:Clock.apk::.*/com.oneplus.deskclock:Clock.apk::false/' "${BASE}/my_stock_extracted/applist/applist.txt"
    sed -i 's/com.oneplus.filemanager:FileManager.apk::.*/com.oneplus.filemanager:FileManager.apk::false/' "${BASE}/my_stock_extracted/applist/applist.txt"
    sed -i 's/net.oneplus.weather:OppoWeather2.apk::.*/net.oneplus.weather:OppoWeather2.apk::false/' "${BASE}/my_stock_extracted/applist/applist.txt"
    sed -i 's/com.coloros.weather.service:OppoWeatherService.apk::.*/com.coloros.weather.service:OppoWeatherService.apk::false/' "${BASE}/my_stock_extracted/applist/applist.txt"
    sed -i 's/com.oplus.wallpapers:Wallpapers.apk::.*/com.oplus.wallpapers:Wallpapers.apk::false/' "${BASE}/my_stock_extracted/applist/applist.txt"

    # Удаляем записи вырезанных пакетов
    for pkg in com.oplus.statistics.rom com.coloros.bootreg com.oplus.games com.oppo.quicksearchbox \
                com.oplus.cast com.oplus.synergy com.oplus.linker com.oplus.apprecover \
                com.oplus.cota com.oplus.cosa com.coloros.childrenspace com.oplus.ocs \
                com.coloros.operationManual com.oneplus.opwlb com.oplus.romupdate \
                com.coloros.smartsidebar com.oplus.viewtalk; do
        sed -i "/${pkg}:/d" "${BASE}/my_stock_extracted/applist/applist.txt"
    done
fi

# 4.2. my_bigball applist.txt
if [ -f "${BASE}/my_bigball_extracted/applist/applist.txt" ]; then
    sed -i 's/com.oneplus.gallery:OppoGallery2.apk::.*/com.oneplus.gallery:OppoGallery2.apk::false/' "${BASE}/my_bigball_extracted/applist/applist.txt"
    for pkg in com.coloros.assistantscreen com.coloros.activation com.google.android.apps.googleassistant; do
        sed -i "/${pkg}:/d" "${BASE}/my_bigball_extracted/applist/applist.txt"
    done
fi

# 4.3. my_heytap applist.txt
if [ -f "${BASE}/my_heytap_extracted/applist/applist.txt" ]; then
    for pkg in com.heytap.mcs com.oplus.interconnectcollectkit com.android.providers.partnerbookmarks com.android.email.partnerprovider; do
        sed -i "/${pkg}:/d" "${BASE}/my_heytap_extracted/applist/applist.txt"
    done
fi

# 4.4. Стандартный список удаляемых системных приложений AOSP (без системных утилит)
mkdir -p "${BASE}/system_extracted/system/etc/permissions"
cat << 'EOF' > "${BASE}/system_extracted/system/etc/permissions/pms_sysapp_removable_system_list.txt"
com.android.calculator2
com.android.calendar
com.android.dreams.basic
com.android.email
com.android.exchange
com.android.musicfx
com.android.quicksearchbox
EOF

echo "=== [5/5] Зачистка битых символических ссылок (ПРОПУЩЕНО: во избежание удаления системных runtime-ссылок на /apex) ==="
# STRICT BAN: Не использовать `find -xtype l -delete`, так как он проверяет пути относительно корня хоста (Linux PC),
# где /apex, /system, /product отсутствуют, и ошибочно удаляет /system/bin/linker64, /system/lib64/libc.so и т.д.

echo "[+] Очистка прошивки и разблокировка удаления приложений успешно завершены!"
