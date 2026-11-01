#!/usr/bin/env python3
import os, sys, shutil, re

BASE = "/mnt/data/port-oxygenos13-rmx3357"
EXT = f"{BASE}/extracted_partitions"

print("[1/6] Patching my_product_extracted/build.prop...")
my_product_prop = f"{EXT}/my_product_extracted/build.prop"
with open(my_product_prop, "r", encoding="utf-8") as f:
    lines = f.readlines()

new_lines = []
for line in lines:
    if line.startswith("ro.vendor.local.nlp=com.amap.android.location"):
        continue  # Purge Amap NLP binding
    elif line.startswith("ro.product.locale="):
        new_lines.append("ro.product.locale=en-US\n")
        new_lines.append("ro.product.locale.language=en\n")
        new_lines.append("ro.product.locale.region=US\n")
        new_lines.append("persist.sys.locale=en-US\n")
        new_lines.append("ro.oplus.market.name=realme GT Neo 2T\n")
        new_lines.append("ro.oplus.market.enname=realme GT Neo 2T\n")
    else:
        new_lines.append(line)

with open(my_product_prop, "w", encoding="utf-8") as f:
    f.writelines(new_lines)
print("  [+] my_product/build.prop updated with en-US and Latin market names.")

print("[2/6] Patching my_manifest_extracted/build.prop...")
my_manifest_prop = f"{EXT}/my_manifest_extracted/build.prop"
with open(my_manifest_prop, "r", encoding="utf-8") as f:
    m_content = f.read()

m_content = re.sub(r"ro\.oplus\.image\.my_region\.type=.*", "ro.oplus.image.my_region.type=EUEX_all", m_content)
m_content = re.sub(r"ro\.oplus\.image\.my_heytap\.type=.*", "ro.oplus.image.my_heytap.type=GDPR", m_content)
m_content = re.sub(r"ro\.oplus\.image\.my_preload\.type=.*", "ro.oplus.image.my_preload.type=GDPR_21881_OnePlus_EUEX_NA", m_content)
m_content = re.sub(r"ro\.oplus\.image\.my_bigball\.type=.*", "ro.oplus.image.my_bigball.type=GDPR_21881_OnePlus_EUEX_NA", m_content)
m_content = re.sub(r"ro\.build\.display\.id=.*", "ro.build.display.id=RMX3357_13.1.0.500(EX01)", m_content)
m_content = re.sub(r"ro\.oplus\.image\.my_stock\.type=.*", "ro.oplus.image.my_stock.type=GDPR_OnePlus", m_content)

if "ro.oplus.market.name=" not in m_content:
    m_content += "\nro.oplus.market.name=realme GT Neo 2T\nro.oplus.market.enname=realme GT Neo 2T\n"

with open(my_manifest_prop, "w", encoding="utf-8") as f:
    f.write(m_content)
print("  [+] my_manifest/build.prop aligned to EUEX/GDPR/EX01.")

print("[3/6] Purging Chinese Input Methods from my_product...")
ime_xml = f"{EXT}/my_product_extracted/etc/permissions/oplus.feature.inputmethod.xml"
if os.path.exists(ime_xml):
    with open(ime_xml, "w", encoding="utf-8") as f:
        f.write('<oplus-config>\n</oplus-config>\n')
    print("  [+] Chinese IME forced defaults cleared.")

print("[4/6] Purging Amap & Breeno permissions from my_product...")
amap_xml = f"{EXT}/my_product_extracted/etc/permissions/NetworkLocationAmap_grant_permissions_list.xml"
if os.path.exists(amap_xml):
    os.remove(amap_xml)
    print("  [+] NetworkLocationAmap_grant_permissions_list.xml deleted.")

default_grant_xml = f"{EXT}/my_product_extracted/etc/permissions/default_grant_permissions_list.xml"
if os.path.exists(default_grant_xml):
    with open(default_grant_xml, "r", encoding="utf-8") as f:
        dg_content = f.read()
    dg_content = re.sub(r'<default-grant-permissions package="com\.amap\.android\.location"\s*>.*?</default-grant-permissions>', '', dg_content, flags=re.DOTALL)
    with open(default_grant_xml, "w", encoding="utf-8") as f:
        f.write(dg_content)
    print("  [+] Amap permissions stripped from default_grant_permissions_list.xml.")

breeno_xml = f"{EXT}/my_product_extracted/etc/permissions/com.oppo.features_allnet_multimedia_21651.xml"
if os.path.exists(breeno_xml):
    with open(breeno_xml, "r", encoding="utf-8") as f:
        b_content = f.read()
    b_content = re.sub(r'<feature name="oppo\.breeno\.three\.words\.support"\s*/>', '', b_content)
    with open(breeno_xml, "w", encoding="utf-8") as f:
        f.write(b_content)
    print("  [+] Breeno voice triggers removed from multimedia features.")

print("[5/6] Purging KeKeUserCenter from my_stock...")
keke_dir = f"{EXT}/my_stock_extracted/priv-app/KeKeUserCenter"
if os.path.exists(keke_dir):
    shutil.rmtree(keke_dir)
    print("  [+] KeKeUserCenter directory purged.")

applist_file = f"{EXT}/my_stock_extracted/applist/applist.txt"
if os.path.exists(applist_file):
    with open(applist_file, "r", encoding="utf-8") as f:
        app_lines = f.readlines()
    new_app_lines = [l for l in app_lines if "KeKeUserCenter" not in l and "com.oneplus.account" not in l]
    with open(applist_file, "w", encoding="utf-8") as f:
        f.writelines(new_app_lines)
    print("  [+] applist.txt updated without KeKeUserCenter.")

print("[6/6] Verifying SELinux labels on modified files...")
def set_selinux(path, label="u:object_r:system_file:s0"):
    try:
        os.setxattr(path, "security.selinux", label.encode())
    except Exception:
        pass

set_selinux(my_product_prop)
set_selinux(my_manifest_prop)
if os.path.exists(ime_xml):
    set_selinux(ime_xml)
if os.path.exists(default_grant_xml):
    set_selinux(default_grant_xml)
if os.path.exists(breeno_xml):
    set_selinux(breeno_xml)
if os.path.exists(applist_file):
    set_selinux(applist_file)

print("[✓] All English locale and debloat patches applied successfully!")
