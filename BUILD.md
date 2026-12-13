# OxygenOS 13.1 · Build and verification / Сборка и проверка

[English](#english) | [Русский](#русский) · [Inputs / Источники](PROVENANCE.md) · [Actions](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/actions/workflows/firmware.yml)

## English

### GitHub Actions

Pull requests run static checks, installer tests and a simulated release. A push to main also builds `super.img` on a GitHub-hosted runner. [The workflow](.github/workflows/firmware.yml) restores the OnePlus ZIP, the required realme files and the port binaries by manifest hash. On a cache miss it downloads and verifies the inputs again. The cache is disposable. For the original URLs, mirrors and exact hashes see [firmware sources](PROVENANCE.md).

Push an annotated SSH-signed tag such as `v2026.12.14-beta.1` at the tip of main. The supported suffixes are `-alpha.N`, `-beta.N` and `-rc.N`. GitHub must verify the signature, and the signing key must match [.github/release-signers](.github/release-signers). After the build and QEMU tests, Actions creates a draft with English and Russian notes, verifies the uploaded parts and publishes a prerelease. After publication, Actions updates the download links, part names and checksum on main if the branch still points to the tagged commit. Pushing main alone never publishes.

To retry, choose **Actions → OxygenOS 13.1 → Run workflow** on main and enter the signed tag. A matching empty draft with release notes can be reused. Inspect partial uploads first. The workflow refuses to replace existing assets or published releases.

### Reproduce the image

Start at the repository root on Linux with Bash, GNU coreutils, findutils, awk, tar, curl, jq, aria2, brotli, zstd, unzip, Git, Go, GCC, liblzma development headers, Python 3.11+, erofs-utils, e2fsprogs, Android tools including `lpmake`, Bubblewrap, OpenSSH and `qemu-aarch64-static`. Allow 45 GiB for the cache, extracted partitions and output. The workflow uses Arch Linux for packing. A different tool version may change the bytes. Any mismatched partition or final checksum stops the build.

```bash
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH"
GOBIN="$HOME/.local/bin" CGO_ENABLED=1 go install github.com/ssut/payload-dumper-go@v0.0.0-20260923043722-c3a50ba8d784
cache="$HOME/.cache/rmx3357-ota"
out=$(mktemp -d "$HOME/rmx3357.XXXXXXXX")
scripts/fetch_inputs.sh "$cache"
scripts/build_ota.sh "$cache" "$out"
(cd "$out/build" && sha256sum -c "$OLDPWD/manifests/module-fix-super.sha256")
OOS_SYSTEM="$out/build/root/system" OOS_RUNTIME="$out/build/runtime" python3 -B -m unittest discover -v -s tests
tests/release.sh
```

The result is `$out/build/super.img`. Keep the cache for repeat builds. The output directory must be empty at the start. For a local realme ZIP, pass `REALME_OTA=/absolute/path/to/realme.zip` to the fetch command with an empty cache. Set `STOCK_SOURCE=ota` to require the Chinese download on a cold cache or `STOCK_SOURCE=kit` to use the verified subset. Automatic mode falls back on download failure. A checksum mismatch stops processing.

To change the port, review [file operations](manifests/ota/changes.json) and update the [overlay hashes](manifests/ota/overlay.sha256) for intentional edits. The packer reads donor metadata and uses [fixed UUIDs and timestamps](manifests/ota/erofs.txt). Review each changed image before updating the output manifests. `scripts/build_super.sh` accepts a directory of 15 verified images and a new output path. Its `--alpha.1` option and `scripts/rebuild_module_fix.sh` are historical tools outside the OTA workflow.

### Build the app sources

Use Android SDK platform 34, Build Tools 35.0.0, JDK 17, and `zip`. Set `ANDROID_HOME` and `APK_KEYSTORE` to your SDK and local signing key. The FontRedirectionHook build also needs `XPOSED_API_JAR` pointing to an Xposed API stub. These builds produce APKs for local testing.

```bash
bash modules/font_redirection_xposed/build_module.sh
bash tools/bypass_charge_tile/build_tile_apk.sh
```

### Download and verify the image

Download all four parts and `SHA256SUMS` from [Beta 1](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.14-beta.1) into an empty directory with 12 GiB free. In that directory run the following commands in Bash.

```bash
set -euo pipefail
sha256sum --strict -c SHA256SUMS
test ! -e super.img
cat RMX3357-OxygenOS-13.1-2026.12.14-beta.1-super.img.part{01,02,03,04} > super.img
echo '08ac53d60f06e6789c87b0f42b48f815646eca0069414e38d00faffe6ba06094  super.img' | sha256sum -c -
```

### Test on RMX3357

Testers need a known-good rollback image and an unlocked RMX3357. Use regular bootloader fastboot for `super` updates (`adb reboot bootloader`, `is-userspace: no`). Fastbootd lost USB on this device during a checked transfer. The reference live test used a separate NeoCore development kernel and companion that were built together.

Back up data and keep a working matching set of super, boot and companion files for rollback. Verify the model, the hash and `fastboot getvar is-userspace` before writing. Only on an unlocked RMX3357 already running a compatible port with `is-userspace: no`, use `fastboot -S 64M flash super super.img`. Stop on transfer errors and restore the known-good set before retrying. Never flash the donor ZIP or technical archives. The tested update preserved user data. A clean migration from stock has not been validated here.

[NeoCore Development 51cd3b50d](https://github.com/gimgiwer/kernel-realme-gt-neo-2t/actions/runs/49117747070) booted twice with Alpha 2 in Permissive mode. SystemUI, root and all 79 kernel module hashes were checked. Enforcing and actual removal of KernelSU modules remain untested. The QEMU test runs the installer with Android's ARM64 shell and simulated modules. It cannot verify boot or radio, display and camera hardware.

## Русский

### GitHub Actions

В пул-реквестах проверяются скрипты, файлы порта, установщик и пробная публикация с заглушками. После отправки в main [GitHub Actions](.github/workflows/firmware.yml) собирает `super.img` на сервере GitHub. Ключ кэша зависит от манифестов. В кэше хранятся ZIP OnePlus, нужная часть стока realme и бинарные файлы порта. Если кэш исчезнет, сборщик заново скачает файлы и сверит контрольные суммы. [Оригинальные ссылки, зеркала и хеши](PROVENANCE.md#русский)

Отправьте аннотированный тег с SSH-подписью на текущем коммите main, например `v2026.12.14-beta.1`. Поддерживаются суффиксы `-alpha.N`, `-beta.N` и `-rc.N`. GitHub должен подтвердить подпись, а ключ должен совпасть с [.github/release-signers](.github/release-signers). После сборки и тестов в QEMU Actions создаёт черновик с описанием на английском и русском языках, проверяет загруженные части и публикует предварительный выпуск. После публикации Actions обновляет ссылки, имена частей и хеш в main, если ветка всё ещё указывает на отмеченный тегом коммит. Обычный push в main ничего не публикует.

Для повторной попытки выберите **Actions → OxygenOS 13.1 → Run workflow** на main и введите подписанный тег. Подойдёт существующий черновик с таким же названием и описанием без вложений. После обрыва передачи проверьте вложения. Процесс не заменяет ранее загруженные файлы и опубликованные релизы.

### Воспроизведение образа

Запускайте команды из корня репозитория в Linux. Понадобятся Bash, GNU coreutils, findutils, awk, tar, curl, jq, aria2, brotli, zstd, unzip, Git, Go, GCC, заголовки liblzma, Python 3.11+, erofs-utils, e2fsprogs, Android tools с `lpmake`, Bubblewrap, OpenSSH и `qemu-aarch64-static`. Оставьте 45 ГиБ под кэш, распаковку и результат. В CI упаковка идёт в Arch Linux. Версия упаковщика может повлиять на содержимое образов. Если хеш хотя бы одного раздела или всего образа отличается, сборка остановится.

```bash
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH"
GOBIN="$HOME/.local/bin" CGO_ENABLED=1 go install github.com/ssut/payload-dumper-go@v0.0.0-20260923043722-c3a50ba8d784
cache="$HOME/.cache/rmx3357-ota"
out=$(mktemp -d "$HOME/rmx3357.XXXXXXXX")
scripts/fetch_inputs.sh "$cache"
scripts/build_ota.sh "$cache" "$out"
(cd "$out/build" && sha256sum -c "$OLDPWD/manifests/module-fix-super.sha256")
OOS_SYSTEM="$out/build/root/system" OOS_RUNTIME="$out/build/runtime" python3 -B -m unittest discover -v -s tests
tests/release.sh
```

Готовый образ лежит в `$out/build/super.img`. Для повторной сборки оставьте кэш и создайте пустой выходной каталог. При первом заполнении кэша можно указать перед командой загрузки `REALME_OTA=/полный/путь/realme.zip` для своего архива, `STOCK_SOURCE=ota` для обязательной загрузки из Китая или `STOCK_SOURCE=kit` для резервного набора. По умолчанию резерв используется при сбое загрузки. Если контрольная сумма скачанного файла отличается, сборка остановится.

При изменении порта проверьте [операции с файлами](manifests/ota/changes.json) и обновите [хеши изменённых файлов](manifests/ota/overlay.sha256). Упаковщик использует метаданные донора и [фиксированные UUID и время](manifests/ota/erofs.txt). Перед обновлением эталонных сумм проверьте каждый изменённый образ. Для сборки из готовых разделов передайте `scripts/build_super.sh` каталог с 15 проверенными образами и новый путь для результата. Параметр `--alpha.1` и скрипт `scripts/rebuild_module_fix.sh` оставлены для старых сборок. В текущей сборке из OTA они не используются.

### Сборка приложений

Понадобятся Android SDK Platform 34, Build Tools 35.0.0, JDK 17 и `zip`. В `ANDROID_HOME` укажите путь к SDK, в `APK_KEYSTORE` — путь к своему ключу подписи. Для FontRedirectionHook задайте `XPOSED_API_JAR` с путём к заглушкам Xposed API. Полученные APK подходят для локальной проверки.

```bash
bash modules/font_redirection_xposed/build_module.sh
bash tools/bypass_charge_tile/build_tile_apk.sh
```

### Скачивание и проверка образа

Скачайте четыре части и `SHA256SUMS` из [Beta 1](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.14-beta.1) в пустой каталог на диске с 12 ГиБ свободного места. В этом каталоге выполните команды в Bash.

```bash
set -euo pipefail
sha256sum --strict -c SHA256SUMS
test ! -e super.img
cat RMX3357-OxygenOS-13.1-2026.12.14-beta.1-super.img.part{01,02,03,04} > super.img
echo '08ac53d60f06e6789c87b0f42b48f815646eca0069414e38d00faffe6ba06094  super.img' | sha256sum -c -
```

### Проверка на RMX3357

Для проверки нужен RMX3357 с разблокированным загрузчиком и рабочий образ для отката. Обновляйте `super` через Fastboot загрузчика (`adb reboot bootloader`, `is-userspace: no`). На этом устройстве при передаче через fastbootd оборвалось USB-соединение. Декабрьский образ проверялся с ядром NeoCore и модулем-компаньоном из одной тестовой сборки.

Сохраните данные и подготовьте совместимые образы super, boot и компаньон для отката. Сверьте модель, хеш и результат `fastboot getvar is-userspace`. Только для обновления совместимого порта на разблокированном RMX3357 при `is-userspace: no` используйте `fastboot -S 64M flash super super.img`. При сбое передачи остановитесь и восстановите рабочий комплект. Донорский ZIP и технические архивы прошивать нельзя. При проверенном обновлении данные сохранились. Чистый переход со стока здесь не проверяли.

С [NeoCore Development 51cd3b50d](https://github.com/gimgiwer/kernel-realme-gt-neo-2t/actions/runs/49117747070) телефон дважды загрузился в Permissive. Проверены SystemUI, root и хеши всех 79 модулей ядра. Enforcing и удаление настоящих модулей KernelSU пока не проверяли. QEMU запускает установщик в оболочке Android ARM64 с заглушками модулей. Загрузку телефона, связь, дисплей и камеру нужно проверять на устройстве.
