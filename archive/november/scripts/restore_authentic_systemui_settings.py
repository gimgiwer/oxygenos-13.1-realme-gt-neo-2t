import os, sys, shutil, subprocess, tempfile

BASE = "/mnt/data/port-oxygenos13-rmx3357"
EXT = f"{BASE}/extracted_partitions"
OTA = f"{BASE}/extracted_ota"

print("=== [1/4] Извлечение официальных SystemUI и Settings из donor OTA ===")
tmp_sysext = tempfile.mkdtemp(prefix="donor_sysext_apps_")

try:
    subprocess.run(["fsck.erofs", f"--extract={tmp_sysext}", "--xattrs", f"{OTA}/system_ext.img"], check=True, stdout=subprocess.DEVNULL)

    targets = [
        ("priv-app/SystemUI", f"{EXT}/system_ext_extracted/priv-app/SystemUI"),
        ("priv-app/Settings", f"{EXT}/system_ext_extracted/priv-app/Settings"),
    ]

    for rel_src, dst_dir in targets:
        src_dir = os.path.join(tmp_sysext, rel_src)
        if os.path.exists(src_dir):
            if os.path.exists(dst_dir):
                shutil.rmtree(dst_dir)
            shutil.copytree(src_dir, dst_dir)
            # Fix ownership and selinux
            for root, dirs, files in os.walk(dst_dir):
                for name in dirs + files:
                    p = os.path.join(root, name)
                    donor_p = os.path.join(src_dir, os.path.relpath(p, dst_dir))
                    try:
                        st = os.lstat(donor_p)
                        os.lchown(p, st.st_uid, st.st_gid)
                        if not os.path.islink(p):
                            os.chmod(p, st.st_mode & 0o7777)
                        selabel = os.getxattr(donor_p, "security.selinux", follow_symlinks=False)
                        os.setxattr(p, "security.selinux", selabel, follow_symlinks=False)
                    except Exception:
                        pass
            print(f"  [+] Успешно восстановлен официальный пакет: {rel_src}")

finally:
    shutil.rmtree(tmp_sysext, ignore_errors=True)

print("=== [2/4] Проверка подписи восстановленных APK ===")
for apk_rel in ["priv-app/SystemUI/SystemUI.apk", "priv-app/Settings/Settings.apk"]:
    full_apk = f"{EXT}/system_ext_extracted/{apk_rel}"
    res = subprocess.run(["keytool", "-printcert", "-jarfile", full_apk], stdout=subprocess.PIPE, text=True)
    if "AndroidTeam" in res.stdout and "Oplus" in res.stdout:
        print(f"  [OK] {apk_rel}: подпись OPlus официальная!")
    else:
        print(f"  [FAIL] {apk_rel}: подпись НЕ OPlus!")
        sys.exit(1)

print("[+] Готово к пересборке!")
