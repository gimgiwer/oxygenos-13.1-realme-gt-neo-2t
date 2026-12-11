# Build the alpha image

The assembly step starts with the 15 prepared RMX3357 EROFS images in [the alpha input manifest](manifests/alpha.1-partitions.sha256). Of these, `vendor`, `odm`, `my_company` and `my_engineering` come directly from the [pinned donor inputs](manifests/alpha.1-donor-passthrough.sha256). The other 11 are the partition images from the port workspace. The public source tree cannot regenerate those 11 inputs from the stock OTA alone. The prepared partitions and ready-to-flash image are not distributed here.

## Assemble super

Use Linux with Bash, GNU coreutils, `lpmake` and `fsck.erofs`. The output was verified with Arch Linux `android-tools 37.0.1-1.1` and `erofs-utils 1.9.4-2`.

```bash
./scripts/build_super.sh /path/to/partition-images ./super.img
```

The script checks every input against its SHA-256, checks the EROFS images, and publishes the local output only if it matches [the reference super SHA-256](manifests/alpha.1-super.sha256). The result is a sparse image for RMX3357. It expands to 10,200,547,328 bytes.

## Repack a staged partition

The workspace should contain `extracted_ota/<partition>.img` and `extracted_partitions/<partition>_extracted/`. The packer reads ownership, mode and security metadata from the donor image. `SOURCE_DATE_EPOCH` supplies the file timestamp. The published alpha reference used `1672531200`; new upgrades need a new build timestamp so Android rereads APK certificates.

```bash
FIRMWARE_WORKSPACE=/path/to/workspace SOURCE_DATE_EPOCH=1672531200 \
  python3 scripts/sync_git_diff_to_extracted.py --package system_ext ./system_ext.img
```

Repacking a staged tree can change the EROFS image UUID and checksum. The exact-alpha assembly accepts only the pinned partition images.

## Build the app sources

Use Android SDK platform 34, Build Tools 35.0.0, JDK 17, and `zip`. Set `ANDROID_HOME` and `APK_KEYSTORE` to your SDK and local signing key. The FontRedirectionHook build also needs `XPOSED_API_JAR` pointing to an Xposed API stub. These builds produce APKs for local testing.

```bash
bash modules/font_redirection_xposed/build_module.sh
bash tools/bypass_charge_tile/build_tile_apk.sh
```

## Test on RMX3357

Testers need a known-good rollback image and an unlocked RMX3357. Use regular bootloader fastboot for `super` updates (`adb reboot bootloader`, `is-userspace: no`). Fastbootd lost USB on this device during a checked transfer. The reference live test used a separate NeoCore development kernel and companion that were built together.
