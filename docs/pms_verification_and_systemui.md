# Package Manager Service (PMS) Verification & SystemUI Parity

> Historical notes · Архивные заметки. [Current build / Актуальная сборка](../BUILD.md)

## 1. Root Cause Resolution: App Installation System Crash
### Symptom
Installing any third-party APK caused an immediate bootloop / crash of `system_server`:
```text
NullPointerException: pkg name: <package> does not have a corresponding entry in mPackages
    at com.android.server.pm.KeySetManagerService.removeAppKeySetDataLPw(KeySetManagerService.java:592)
    at com.android.server.pm.PackageManagerService.commitReconciledScanResultLocked(PackageManagerService.java:...)
```

### Technical Root Cause
A naive signature bypass modification in `services.jar` (`PackageManagerServiceUtils.verifySignatures()`) returned `true` unconditionally.
In Android 13/14, this trick causes `ReconciledPackage` to conclude that the package key-set has been rotated or invalidated, setting `mRemoveAppKeySetData = true`.
When a brand new package is installed for the first time, `mPackages` has no existing entry for this package name, triggering a null pointer dereference in `removeAppKeySetDataLPw`.

### Solution & Invariant
- Untouched pristine `services.jar` and its precompiled ART/ODEX/VDEX runtime artifacts (`services.odex`, `services.vdex`, `services.art`) are maintained.
- Signature verification conforms 100% to upstream AOSP and OPlus CTS standards.

## 2. Authentic SystemUI & Settings Restoration
- Authenticity verified via APK signature schemes (v1 + v2 + v3):
  * `SystemUI.apk`: CN=AndroidTeam, OU=Oplus, O=Oplus, C=CN
  * `Settings.apk`: CN=AndroidTeam, OU=Oplus, O=Oplus, C=CN
- Call recording unsuppressed via extension XMLs rather than bytecode patching.
- SuperDart 65W charging animations and wattage display enabled via OEM feature flags (`com.oplus.app-features.xml`, `oplus.feature.bsp.charge.xml`).
