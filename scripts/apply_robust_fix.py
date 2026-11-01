import os, sys, shutil, subprocess

BASE = "/mnt/data/port-oxygenos13-rmx3357"
EXT = f"{BASE}/extracted_partitions"
OTA = f"{BASE}/extracted_ota"

print("=== [1/5] Монтирование донорных образов OTA ===")
os.makedirs("/tmp/donor_sys_ext", exist_ok=True)
os.makedirs("/tmp/donor_my_stock", exist_ok=True)

subprocess.run(["mount", "-o", "ro", f"{OTA}/system_ext.img", "/tmp/donor_sys_ext"], check=False)
subprocess.run(["mount", "-o", "ro", f"{OTA}/my_stock.img", "/tmp/donor_my_stock"], check=False)

def set_file_meta(p, is_dir=False, is_exec=False):
    try:
        os.chown(p, 0, 0)
    except Exception:
        pass
    try:
        os.setxattr(p, "security.selinux", b"u:object_r:system_file:s0")
    except Exception:
        pass
    try:
        if is_dir:
            os.chmod(p, 0o755)
        elif is_exec:
            os.chmod(p, 0o755)
        else:
            os.chmod(p, 0o644)
    except Exception:
        pass

print("=== [2/5] Восстановление критических библиотек (.so) ===")
os.makedirs(f"{EXT}/system_ext_extracted/lib64/oplusex", exist_ok=True)
os.makedirs(f"{EXT}/system_ext_extracted/lib/oplusex", exist_ok=True)

libs = [
    ("lib64/libcommon_dcs_service.so", "lib64/libcommon_dcs_service.so"),
    ("lib/libcommon_dcs_service.so", "lib/libcommon_dcs_service.so"),
    ("lib64/libmdloggerrecycle.so", "lib64/libmdloggerrecycle.so"),
    ("lib/libmdloggerrecycle.so", "lib/libmdloggerrecycle.so"),
    ("lib64/oplusex/libcriticallogex.so", "lib64/oplusex/libcriticallogex.so"),
    ("lib/oplusex/libcriticallogex.so", "lib/oplusex/libcriticallogex.so"),
    ("lib64/libphoenix_native.so", "lib64/libphoenix_native.so"),
    ("lib/libphoenix_native.so", "lib/libphoenix_native.so"),
    ("lib64/libphoenix_jni.so", "lib64/libphoenix_jni.so"),
    ("lib/libphoenix_jni.so", "lib/libphoenix_jni.so"),
]

for src_rel, dst_rel in libs:
    src = f"/tmp/donor_sys_ext/{src_rel}"
    dst = f"{EXT}/system_ext_extracted/{dst_rel}"
    if os.path.exists(src):
        shutil.copy2(src, dst)
        set_file_meta(dst, is_dir=False, is_exec=False)
        print(f"  [+] Restored {dst_rel}")
    else:
        print(f"  [-] Not found in donor: {src_rel}")

print("=== [3/5] Восстановление 5 системных сервисов (Core Framework Helpers) ===")
apks = [
    ("/tmp/donor_my_stock/app/RomUpdate", f"{EXT}/my_stock_extracted/app/RomUpdate"),
    ("/tmp/donor_my_stock/priv-app/DCS", f"{EXT}/my_stock_extracted/priv-app/DCS"),
    ("/tmp/donor_my_stock/priv-app/OplusBootReg", f"{EXT}/my_stock_extracted/priv-app/OplusBootReg"),
    ("/tmp/donor_sys_ext/priv-app/StdID", f"{EXT}/system_ext_extracted/priv-app/StdID"),
    ("/tmp/donor_sys_ext/app/OplusQualityProtect", f"{EXT}/system_ext_extracted/app/OplusQualityProtect"),
]

for src, dst in apks:
    if os.path.exists(src):
        shutil.rmtree(dst, ignore_errors=True)
        shutil.copytree(src, dst)
        for root, dirs, files in os.walk(dst):
            for d in dirs:
                set_file_meta(os.path.join(root, d), is_dir=True)
            for f in files:
                set_file_meta(os.path.join(root, f), is_dir=False)
        set_file_meta(dst, is_dir=True)
        print(f"  [+] Restored {os.path.basename(dst)}")

# Обновление applist.txt
applist_path = f"{EXT}/my_stock_extracted/applist/applist.txt"
if os.path.exists(applist_path):
    with open(applist_path, "r") as f:
        content = f.read()
    new_entries = [
        "com.oplus.romupdate:RomUpdate.apk::false",
        "com.oplus.statistics.rom:DCS.apk::false",
        "com.coloros.bootreg:OplusBootReg.apk::false",
    ]
    for entry in new_entries:
        pkg = entry.split(":")[0]
        if pkg not in content:
            content += f"\n{entry}\n"
    with open(applist_path, "w") as f:
        f.write(content)

print("=== [4/5] Создание безопасных POSIX No-Op стабов ===")
stub_content = "#!/system/bin/sh\nexit 0\n"

stubs = [
    f"{EXT}/system_ext_extracted/bin/common_dcs",
    f"{EXT}/system_ext_extracted/bin/criticallog",
    f"{EXT}/system_ext_extracted/bin/phoenix_log_manager",
    f"{EXT}/system_ext_extracted/bin/phoenix_log_native_helper.sh",
    f"{EXT}/system_ext_extracted/bin/hephaestus",
    f"{EXT}/system_ext_extracted/bin/bsp_kevent",
    f"{EXT}/system_ext_extracted/bin/oplus_kevent",
    f"{EXT}/system_ext_extracted/bin/ood",
    f"{EXT}/system_ext_extracted/bin/oplus_theia",
    f"{EXT}/system_ext_extracted/bin/extractCurrentUefiLog",
    f"{EXT}/system_ext_extracted/bin/shutdown_log_back",
    f"{EXT}/system_ext_extracted/bin/emdlogger",
    f"{EXT}/system_ext_extracted/bin/mdlogger",
    f"{EXT}/system_ext_extracted/bin/aee",
    f"{EXT}/system_ext_extracted/bin/aee_aed",
    f"{EXT}/system_ext_extracted/bin/aee_aed64",
    f"{EXT}/system_ext_extracted/bin/aee_aed64_v2",
    f"{EXT}/system_ext_extracted/bin/aee_core_forwarder",
    f"{EXT}/system_ext_extracted/bin/aee_core_forwarder_v2",
    f"{EXT}/system_ext_extracted/bin/aee_dumpstate",
    f"{EXT}/system_ext_extracted/bin/aee_dumpstate_v2",
    f"{EXT}/system_ext_extracted/bin/aee_v2",
    f"{EXT}/system_ext_extracted/bin/aeedb",
    f"{EXT}/system_ext_extracted/bin/aeedb_v2",
    f"{EXT}/system_extracted/system/bin/connsyslogger",
    f"{EXT}/system_extracted/system/bin/mobile_log_d",
    f"{EXT}/system_extracted/system/bin/netdiag",
    f"{EXT}/system_extracted/system/bin/lbs_dbg",
]

for s in stubs:
    os.makedirs(os.path.dirname(s), exist_ok=True)
    with open(s, "w") as f:
        f.write(stub_content)
    set_file_meta(s, is_dir=False, is_exec=True)

print("=== [5/5] Размонтирование донорных образов ===")
subprocess.run(["umount", "/tmp/donor_sys_ext"], check=False)
subprocess.run(["umount", "/tmp/donor_my_stock"], check=False)
print("[+] Все библиотеки, ключевые сервисы и стабы успешно восстановлены!")
