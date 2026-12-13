#!/usr/bin/env python3
import os
import sys
import shutil
import subprocess
import tempfile

BASE = "/mnt/data/port-oxygenos13-rmx3357"
EXT = f"{BASE}/extracted_partitions"
OTA = f"{BASE}/extracted_ota"
STOCK_CONTACTS = "/mnt/data/dsh_scratch/stock_contacts/extracted/priv-app"
APKSIGNER = "/home/gimgiwer/Android/Sdk/build-tools/35.0.0/apksigner"

def sync_tree(src_dir, dst_dir):
    if os.path.exists(dst_dir):
        shutil.rmtree(dst_dir)
    shutil.copytree(src_dir, dst_dir)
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
    print(f"  [+] Restored {src_dir} -> {dst_dir}")

print("=== [1/3] Extracting authentic apps from donor images ===")

# 1. SystemUI from system_ext.img
tmp_sysext = tempfile.mkdtemp(prefix="donor_sysext_")
try:
    subprocess.run(["fsck.erofs", f"--extract={tmp_sysext}", "--xattrs", f"{OTA}/system_ext.img"], check=True, stdout=subprocess.DEVNULL)
    sync_tree(os.path.join(tmp_sysext, "priv-app/SystemUI"), f"{EXT}/system_ext_extracted/priv-app/SystemUI")
finally:
    shutil.rmtree(tmp_sysext, ignore_errors=True)

# 2. Aod & VariUIEngine from my_stock.img
tmp_stock = tempfile.mkdtemp(prefix="donor_stock_")
try:
    subprocess.run(["fsck.erofs", f"--extract={tmp_stock}", "--xattrs", f"{OTA}/my_stock.img"], check=True, stdout=subprocess.DEVNULL)
    sync_tree(os.path.join(tmp_stock, "app/Aod"), f"{EXT}/my_stock_extracted/app/Aod")
    sync_tree(os.path.join(tmp_stock, "app/VariUIEngine"), f"{EXT}/my_stock_extracted/app/VariUIEngine")
finally:
    shutil.rmtree(tmp_stock, ignore_errors=True)

# 3. Contacts & InCallUI from stock_contacts
sync_tree(os.path.join(STOCK_CONTACTS, "Contacts"), f"{EXT}/my_bigball_extracted/priv-app/Contacts")
sync_tree(os.path.join(STOCK_CONTACTS, "InCallUI"), f"{EXT}/my_bigball_extracted/priv-app/InCallUI")

print("\n=== [2/3] Verifying signatures with apksigner ===")
all_verified = True
check_apks = [
    f"{EXT}/system_ext_extracted/priv-app/SystemUI/SystemUI.apk",
    f"{EXT}/my_stock_extracted/app/Aod/Aod.apk",
    f"{EXT}/my_stock_extracted/app/VariUIEngine/VariUIEngine.apk",
    f"{EXT}/my_bigball_extracted/priv-app/Contacts/Contacts.apk",
    f"{EXT}/my_bigball_extracted/priv-app/InCallUI/InCallUI.apk"
]

for apk in check_apks:
    if not os.path.exists(apk):
        print(f"  [FAIL] File missing: {apk}")
        all_verified = False
        continue
    res = subprocess.run([APKSIGNER, "verify", "-v", apk], capture_output=True, text=True)
    if res.returncode == 0 and "Verifies" in res.stdout:
        v3 = "v3 scheme: true" in res.stdout
        print(f"  [OK] {os.path.basename(apk)} (v3={v3})")
    else:
        print(f"  [FAIL] {os.path.basename(apk)} failed verification:\n{res.stderr or res.stdout}")
        all_verified = False

if not all_verified:
    print("\n[!] Signature verification failed for one or more APKs!")
    sys.exit(1)

print("\n=== [3/3] All authentic APKs restored and verified 100%! ===")
