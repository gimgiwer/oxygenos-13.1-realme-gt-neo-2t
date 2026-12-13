import os, sys, shutil, subprocess, tempfile

BASE = "/mnt/data/port-oxygenos13-rmx3357"
EXT = f"{BASE}/extracted_partitions"
OTA = f"{BASE}/extracted_ota"

print("=== [1/3] Извлечение donor images с полными xattrs под root ===")
tmp_sys = tempfile.mkdtemp(prefix="donor_sys_root_")
tmp_sysext = tempfile.mkdtemp(prefix="donor_sysext_root_")

try:
    subprocess.run(["fsck.erofs", f"--extract={tmp_sys}", "--xattrs", f"{OTA}/system.img"], check=True, stdout=subprocess.DEVNULL)
    subprocess.run(["fsck.erofs", f"--extract={tmp_sysext}", "--xattrs", f"{OTA}/system_ext.img"], check=True, stdout=subprocess.DEVNULL)
    
    print("=== [2/3] Синхронизация security.selinux и прав на все файлы и ссылки ===")
    synced_xattrs = 0
    errors = 0

    for donor_dir, target_dir in [(tmp_sys, f"{EXT}/system_extracted"), (tmp_sysext, f"{EXT}/system_ext_extracted")]:
        for root, dirs, files in os.walk(donor_dir):
            for name in dirs + files:
                donor_p = os.path.join(root, name)
                rel = os.path.relpath(donor_p, donor_dir)
                target_p = os.path.join(target_dir, rel)

                if os.path.lexists(target_p):
                    try:
                        # Copy selinux label
                        selabel = os.getxattr(donor_p, "security.selinux", follow_symlinks=False)
                        os.setxattr(target_p, "security.selinux", selabel, follow_symlinks=False)
                        synced_xattrs += 1
                    except Exception as e:
                        errors += 1

                    # Ensure proper ownership
                    try:
                        st = os.lstat(donor_p)
                        os.lchown(target_p, st.st_uid, st.st_gid)
                        if not os.path.islink(target_p):
                            os.chmod(target_p, st.st_mode & 0o7777)
                    except Exception:
                        pass

    print(f"  [+] Успешно синхронизировано {synced_xattrs} SELinux меток (ошибок: {errors})")

finally:
    shutil.rmtree(tmp_sys, ignore_errors=True)
    shutil.rmtree(tmp_sysext, ignore_errors=True)
    print("=== [3/3] Временные каталоги очищены ===")
