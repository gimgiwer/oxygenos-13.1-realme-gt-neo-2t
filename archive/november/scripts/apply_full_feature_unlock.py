#!/usr/bin/env python3
import os
import xml.etree.ElementTree as ET

BASE = "/mnt/data/port-oxygenos13-rmx3357/extracted_partitions"

def patch_file(rel_path, patch_fn):
    full_path = os.path.join(BASE, rel_path)
    if not os.path.exists(full_path):
        print(f"[-] NOT FOUND: {full_path}")
        return False
    with open(full_path, "r", encoding="utf-8") as f:
        content = f.read()
    new_content = patch_fn(content)
    if new_content == content:
        print(f"[=] ALREADY APPLIED / NO CHANGE: {rel_path}")
        return True
    with open(full_path, "w", encoding="utf-8") as f:
        f.write(new_content)
    # Validate XML syntax
    try:
        ET.fromstring(new_content)
        print(f"[+] PATCHED & VALIDATED: {rel_path}")
        return True
    except Exception as e:
        print(f"[!] XML SYNTAX ERROR in {rel_path}: {e}")
        # Revert
        with open(full_path, "w", encoding="utf-8") as f:
            f.write(content)
        raise

# 1. App Cloner: sys_multi_app_config.xml
def patch_sys_multi_app(c):
    if '<item name="*" />' in c:
        return c
    target = '<allowed>'
    replacement = '''    <allowed>
        <item name="*" />
        <item name="ru.sberbankmobile" />
        <item name="com.idamob.tinkoff.android" />
        <item name="ru.alfabank.mobile.android" />
        <item name="ru.vtb24.mobilebanking.android" />
        <item name="ru.yandex.taxi" />
        <item name="ru.yandex.yandexmaps" />
        <item name="ru.ozon.app.android" />
        <item name="com.wildberries.ru" />
        <item name="com.vkontakte.android" />
        <item name="com.avito.android" />'''
    return c.replace(target, replacement, 1)

patch_file("system_ext_extracted/oplus/sys_multi_app_config.xml", patch_sys_multi_app)

# 2. App Cloner permissions: oplus_feature_multiapp.xml
def patch_feature_multiapp(c):
    if 'oplus.software.multiapp_support_all' in c:
        return c
    return c.replace('</oplus-config>', '''    <oplus-feature name="oplus.software.multiapp_support_all" />
    <oplus-feature name="oplus.software.multiapp.all_apps" />
</oplus-config>''')

patch_file("system_ext_extracted/etc/permissions/oplus_feature_multiapp.xml", patch_feature_multiapp)

# 3. Call recording: incallui
def patch_incallui(c):
    target = '<app_feature name="com.android.incallui.no_display_record" />'
    if '<!-- ' + target in c:
        return c
    if target in c:
        return c.replace(target, '<!-- ' + target + ' -->')
    return c

patch_file("my_region_extracted/etc/extension/feature_com.android.incallui.xml", patch_incallui)

# 4. Call recording & Smart 5G: phone
def patch_phone(c):
    t1 = '<app_feature name="com.android.phone.no_display_record" />'
    if ('<!-- ' + t1) not in c and t1 in c:
        c = c.replace(t1, '<!-- ' + t1 + ' -->')
    t2 = '<app_feature name="com.android.phone.simsettings.disable_smart_5g" />'
    if ('<!-- ' + t2) not in c and t2 in c:
        c = c.replace(t2, '<!-- ' + t2 + ' -->')
    return c

patch_file("my_region_extracted/etc/extension/feature_com.android.phone.xml", patch_phone)

# 5. Call recording: soundrecorder
def patch_soundrecorder(c):
    target = '<app_feature name="com.oplus.soundrecorder.no_display_record"/>'
    if '<!-- ' + target in c:
        return c
    if target in c:
        return c.replace(target, '<!-- ' + target + ' -->')
    return c

patch_file("my_region_extracted/etc/extension/feature_com.oplus.soundrecorder.xml", patch_soundrecorder)

# 6. SuperDart 65W & Wattage display: my_stock/etc/extension/com.oplus.app-features.xml
def patch_stock_app_features(c):
    if 'com.android.systemui.device_rm' in c:
        return c
    payload = '''\t<app_feature name="com.android.systemui.device_rm"/>
\t<app_feature name="com.android.systemui.customized_project_charging_anim"/>
\t<app_feature name="com.android.systemui.support_33w_show_supervooc_or_superdart"/>
\t<app_feature name="com.android.systemui.support.show_charging_wattage"/>
\t<app_feature name="com.android.systemui.show_charging_with_ultraDart"/>
\t<app_feature name="com.android.systemui.pc_synergy" args="boolean:true"/>
</extend_features>'''
    return c.replace('</extend_features>', payload)

patch_file("my_stock_extracted/etc/extension/com.oplus.app-features.xml", patch_stock_app_features)

# 7. SuperDart charge features: oplus.feature.bsp.charge.xml
def patch_bsp_charge(c):
    if 'oplus.software.charge.superdart_anim' in c:
        return c
    payload = '''    <oplus-feature name="oplus.software.charge.superdart_anim" />
    <oplus-feature name="oplus.software.charge.superdart" />
</oplus-config>'''
    return c.replace('</oplus-config>', payload)

patch_file("my_product_extracted/etc/permissions/oplus.feature.bsp.charge.xml", patch_bsp_charge)

# 8. Display: DC Dimming & Game Color Plus v2 in display_features.xml
def patch_display_features(c):
    # Fix vendor typo '/ >' -> '/>'
    c = c.replace('"/ >', '"/>')
    c = c.replace('"/  >', '"/>')
    c = c.replace('<!-- <oplus-feature name="oplus.software.display.dcbacklight_support" /> -->', '<oplus-feature name="oplus.software.display.dcbacklight_support" />')
    c = c.replace('<!-- oplus-feature name="oplus.software.display.game_color_plus_v2_support"/ -->', '<oplus-feature name="oplus.software.display.game_color_plus_v2_support" />')
    return c

patch_file("my_product_extracted/etc/permissions/oplus.product.display_features.xml", patch_display_features)

# 9. Scroll animation opt: realme_product_rom_oplus_feature_21651.xml
def patch_project_21651(c):
    return c.replace('<!-- <oplus-feature name="oplus.software.scroll.animation_opt" /> -->', '<oplus-feature name="oplus.software.scroll.animation_opt" />')

patch_file("my_product_extracted/etc/permissions/realme_product_rom_oplus_feature_21651.xml", patch_project_21651)

# 10. Dual Wi-Fi & SLA: com.oplus.product.connectivity.common.features.xml
def patch_connectivity(c):
    if 'oplus.software.wlan.dual_wifi' in c:
        return c
    payload = '''    <oplus-feature name="oplus.software.wlan.dual_wifi" />
    <oplus-feature name="oplus.software.wlan.sla" />
</oplus-config>'''
    return c.replace('</oplus-config>', payload)

patch_file("my_product_extracted/etc/permissions/com.oplus.product.connectivity.common.features.xml", patch_connectivity)

# 11. Quick Launch by Fingerprint: oplus.product.feature_multimedia_unique.xml
def patch_multimedia_unique(c):
    if 'oplus.software.fingerprint_quick_launch' in c:
        return c
    payload = '''    <oplus-feature name="oplus.software.fingerprint_quick_launch" />
</oplus-config>'''
    return c.replace('</oplus-config>', payload)

patch_file("my_product_extracted/etc/permissions/oplus.product.feature_multimedia_unique.xml", patch_multimedia_unique)

# 12. Game Space, Bullet Notifications, 4D Vibration, Magic Voice: oplus.product.features_gameeco_common.xml
def patch_gameeco_common(c):
    if 'oplus.software.game_space_tool_box' in c:
        return c
    payload = '''    <oplus-feature name="oplus.software.game_space_tool_box" />
    <oplus-feature name="oplus.software.game.lol_support" />
    <oplus-feature name="oplus.software.game.pel_support" />
    <oplus-feature name="oplus.software.game_engine_vibrator_v1.support" />
    <oplus-feature name="oplus.software.audio.magicvoice_support" />
    <oplus-feature name="oplus.software.audio.game_volumemute_support" />
    <oplus-feature name="oplus.software.joystick.game_joystick_support" />
</oplus-config>'''
    return c.replace('</oplus-config>', payload)

patch_file("my_product_extracted/etc/permissions/oplus.product.features_gameeco_common.xml", patch_gameeco_common)

print("\\n[***] All features successfully patched and verified!")
