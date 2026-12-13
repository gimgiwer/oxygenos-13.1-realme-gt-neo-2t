# Build guide / Инструкция по сборке

[English](#english) | [Русский](#русский)

## English

### GitHub Actions

Pull requests run syntax, overlay and installer checks. Every push to main also rebuilds the experimental image from the published Alpha on a GitHub-hosted runner. The build verifies all 15 partitions and the final super image, then tests the installer in QEMU using the Android shell. The kernel and hardware still need testing on the RMX3357.

Push an annotated SSH-signed tag such as `v2026.12.13-alpha.2` at the tip of main. The supported suffixes are `-alpha.N`, `-beta.N` and `-rc.N`. GitHub must verify the signature, and the signing key must match [.github/release-signers](.github/release-signers). After the build and QEMU tests, Actions creates a draft with English and Russian notes, verifies the uploaded parts and publishes a prerelease. Pushing main alone never publishes.

To retry, choose **Actions → OxygenOS 13.1 → Run workflow** on main and enter the signed tag. A matching empty draft with release notes can be reused. Inspect partial uploads first. The workflow refuses to replace existing assets or published releases.

[Experimental module fix](docs/module-fix.md) · The local build preserves module removals across reboots by design. Device testing is pending. The Alpha download below is unchanged.

The assembly step starts with the 15 prepared RMX3357 EROFS images in [the alpha input manifest](manifests/alpha.1-partitions.sha256). Of these, `vendor`, `odm`, `my_company` and `my_engineering` come directly from the [pinned donor inputs](manifests/alpha.1-donor-passthrough.sha256). The other 11 are the partition images from the port workspace. The public source tree cannot regenerate those 11 inputs from the stock OTA alone. The prepared partitions are kept in the port workspace.

### Download and verify the alpha

Download `RMX3357-OxygenOS-13.1-alpha.1-super.img.part01` through `part04` into one directory from the [alpha release](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1). Allow about 12 GiB free for the downloads and the assembled image. Run these commands in the download directory on Linux.

```bash
cat RMX3357-OxygenOS-13.1-alpha.1-super.img.part{01,02,03,04} > super.img
printf '%s  %s\n' b17d194128352423ed3847322cae7705067e8c13f5d8d844c1607307d05f05b2 super.img | sha256sum -c
```

Continue with the device checks below after `super.img: OK`.

### Assemble super

Use Linux with Bash, GNU coreutils, `lpmake` and `fsck.erofs`. The output was verified with Arch Linux `android-tools 37.0.1-1.1` and `erofs-utils 1.9.4-2`.

```bash
./scripts/build_super.sh /path/to/partition-images ./super.img
```

The script checks every input against its SHA-256, checks the EROFS images, and publishes the local output only if it matches [the reference super SHA-256](manifests/alpha.1-super.sha256). The result is a sparse image for RMX3357. It expands to 10,200,547,328 bytes.

### Repack a staged partition

The workspace should contain `extracted_ota/<partition>.img` and `extracted_partitions/<partition>_extracted/`. The packer reads ownership, mode and security metadata from the donor image. `SOURCE_DATE_EPOCH` supplies the file timestamp. The published alpha reference used `1672531200`; new upgrades need a new build timestamp so Android rereads APK certificates.

```bash
FIRMWARE_WORKSPACE=/path/to/workspace SOURCE_DATE_EPOCH=1672531200 \
  python3 scripts/sync_git_diff_to_extracted.py --package system_ext ./system_ext.img
```

Repacking a staged tree can change the EROFS image UUID and checksum. The exact-alpha assembly accepts only the pinned partition images.

### Build the app sources

Use Android SDK platform 34, Build Tools 35.0.0, JDK 17, and `zip`. Set `ANDROID_HOME` and `APK_KEYSTORE` to your SDK and local signing key. The FontRedirectionHook build also needs `XPOSED_API_JAR` pointing to an Xposed API stub. These builds produce APKs for local testing.

```bash
bash modules/font_redirection_xposed/build_module.sh
bash tools/bypass_charge_tile/build_tile_apk.sh
```

### Test on RMX3357

Testers need a known-good rollback image and an unlocked RMX3357. Use regular bootloader fastboot for `super` updates (`adb reboot bootloader`, `is-userspace: no`). Fastbootd lost USB on this device during a checked transfer. The reference live test used a separate NeoCore development kernel and companion that were built together.

## Русский

### GitHub Actions

Для пул-реквестов GitHub проверяет синтаксис, файлы порта и работу установщика модулей. При каждом обновлении main он также собирает экспериментальный образ из опубликованной Alpha, сверяет все 15 разделов и итоговый super, затем запускает тесты установщика в Android shell через QEMU. Ядро и работу оборудования ещё нужно проверить на RMX3357.

Отправьте аннотированный тег с SSH-подписью на текущем коммите main, например `v2026.12.13-alpha.2`. Поддерживаются суффиксы `-alpha.N`, `-beta.N` и `-rc.N`. GitHub должен подтвердить подпись, а ключ должен совпасть с [.github/release-signers](.github/release-signers). После сборки и тестов в QEMU Actions создаёт черновик с описанием на английском и русском языках, проверяет загруженные части и публикует предварительный выпуск. Обычный push в main ничего не публикует.

Для повторной попытки выберите **Actions → OxygenOS 13.1 → Run workflow** на main и введите подписанный тег. Подойдёт существующий черновик с таким же названием и описанием без вложений. После обрыва передачи проверьте вложения. Процесс не заменяет ранее загруженные файлы и опубликованные релизы.

[Исправление установки модулей](docs/module-fix.md) · Локальная тестовая сборка учитывает удаление модулей KernelSU. Проверка на телефоне ещё предстоит. В скачиваемой Alpha этой правки нет.

Для сборки нужны 15 подготовленных образов EROFS под RMX3357 из [манифеста альфа-версии](manifests/alpha.1-partitions.sha256). Разделы `vendor`, `odm`, `my_company` и `my_engineering` совпадают с [донорскими образами](manifests/alpha.1-donor-passthrough.sha256). Остальные 11 подготовлены в рабочем дереве порта. Публичный сборщик пока не восстанавливает эти 11 разделов из заводского OTA.

### Скачивание и проверка альфа-версии

Скачайте части с `RMX3357-OxygenOS-13.1-alpha.1-super.img.part01` по `part04` из [альфа-релиза](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1) в одну папку. Для частей и собранного образа потребуется около 12 ГиБ. Выполните в этой папке на Linux.

```bash
cat RMX3357-OxygenOS-13.1-alpha.1-super.img.part{01,02,03,04} > super.img
printf '%s  %s\n' b17d194128352423ed3847322cae7705067e8c13f5d8d844c1607307d05f05b2 super.img | sha256sum -c
```

Перейдите к проверке на устройстве после сообщения `super.img: OK`.

### Сборка super из разделов

Понадобятся Linux, Bash, GNU coreutils, `lpmake` и `fsck.erofs`. Результат проверен на Arch Linux с пакетами `android-tools 37.0.1-1.1` и `erofs-utils 1.9.4-2`.

```bash
./scripts/build_super.sh /path/to/partition-images ./super.img
```

Сборщик проверит SHA-256 и EROFS каждого раздела. Он сохранит результат, только если его хеш совпадёт с [эталоном](manifests/alpha.1-super.sha256). На устройстве разрежённый образ займёт 10 200 547 328 байт.

### Перепаковка раздела

В рабочей папке нужны донорский образ `extracted_ota/<раздел>.img` и подготовленное дерево `extracted_partitions/<раздел>_extracted/`. Сборщик берёт из донорского образа владельцев файлов, права доступа и метаданные безопасности. `SOURCE_DATE_EPOCH` задаёт время изменения файлов. У декабрьского образа оно равно `1672531200`. Для следующих обновлений задавайте новое время, чтобы Android перечитал сертификаты APK.

```bash
FIRMWARE_WORKSPACE=/path/to/workspace SOURCE_DATE_EPOCH=1672531200 \
  python3 scripts/sync_git_diff_to_extracted.py --package system_ext ./system_ext.img
```

При перепаковке могут измениться UUID и хеш образа EROFS. Для побайтового воспроизведения альфа-образа сборщик принимает разделы с хешами из манифеста.

### Сборка приложений

Понадобятся Android SDK Platform 34, Build Tools 35.0.0, JDK 17 и `zip`. В `ANDROID_HOME` укажите путь к SDK, в `APK_KEYSTORE` — путь к своему ключу подписи. Для FontRedirectionHook задайте `XPOSED_API_JAR` с путём к заглушкам Xposed API. Полученные APK подходят для локальной проверки.

```bash
bash modules/font_redirection_xposed/build_module.sh
bash tools/bypass_charge_tile/build_tile_apk.sh
```

### Проверка на RMX3357

Для проверки нужен RMX3357 с разблокированным загрузчиком и рабочий образ для отката. Обновляйте `super` через Fastboot загрузчика (`adb reboot bootloader`, `is-userspace: no`). На этом устройстве при передаче через fastbootd оборвалось USB-соединение. Декабрьский образ проверялся с ядром NeoCore и модулем-компаньоном из одной тестовой сборки.
