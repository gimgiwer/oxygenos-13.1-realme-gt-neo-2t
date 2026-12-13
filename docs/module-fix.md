# OxygenOS 13.1 · KernelSU module ownership

[English](#english) · [Русский](#русский)

## English

This experimental RMX3357 image changes one script in `system_ext`. The early installer used to write its completion marker and ignore it on the next boot. Removing Hybrid Mount, NeoZygisk or Vector left an empty slot that the installer filled again. The revised script honours either completion marker and still calls the regular KernelSU post-fs-data hook. Fresh installs keep the original defaults. A factory reset clears both markers. This change does not uninstall existing modules.

The published [Alpha](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1) remains the baseline. Only the new local image contains this fix. Tests cover the installer with mock payloads. A boot on RMX3357 and a real removal across two restarts are still pending. No change to the kernel or SELinux mode is included.

## Русский

В экспериментальной сборке для RMX3357 изменён один скрипт в `system_ext`. Раньше при следующей загрузке установщик игнорировал собственную отметку и мог вернуть удалённые Hybrid Mount, NeoZygisk и Vector. Теперь он учитывает отметки обоих этапов установки и по-прежнему вызывает штатный обработчик KernelSU post-fs-data. При чистой установке сохраняется исходный набор модулей. Сброс данных очищает обе отметки. Уже установленные модули автоматически не удаляются.

В опубликованной [Alpha](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1) этой правки нет. Проверки установщика проводились с заглушками. На RMX3357 ещё нужно проверить загрузку и удаление модуля с двумя последующими перезагрузками. Ядро и режим SELinux эта сборка не меняет.

## Rebuild from Alpha · Сборка из Alpha

Use Linux with erofs-utils 1.9.4, Android partition tools and Python 3. Start in the repository root. Provide the 15 prepared Alpha images or obtain them with `simg2img` and `lpunpack` from a verified Alpha super. Allow 30 GiB for the expanded images and build outputs.

Запустите команды из корня репозитория в Bash. Укажите абсолютный путь к каталогу с 15 разделами Alpha. Их можно извлечь из проверенного образа super с помощью simg2img и lpunpack. Исходные образы остаются без изменений. Для распаковки и сборки освободите 30 ГиБ.

```bash
set -euo pipefail
alpha=/absolute/path/to/alpha-partitions
repo=$PWD
work=$(mktemp -d)
(cd "$alpha" && sha256sum --strict -c "$repo/manifests/alpha.1-partitions.sha256")
mkdir "$work"/{inputs,extracted_partitions,extracted_ota}
while read -r digest name; do
    if [[ $name != system_ext.img ]]; then
        ln -s "$alpha/$name" "$work/inputs/$name"
    fi
done < manifests/alpha.1-partitions.sha256
ln -s "$alpha/system_ext.img" "$work/extracted_ota/system_ext.img"
ext=$work/extracted_partitions/system_ext_extracted
fsck.erofs --extract="$ext" "$alpha/system_ext.img"
install -m 755 partitions/system_ext/bin/ksu_module_installer.sh "$ext/bin/ksu_module_installer.sh"
FIRMWARE_WORKSPACE="$work" SOURCE_DATE_EPOCH=1797181818 \
    EROFS_UUID=a0af781c-a72e-45db-8b5a-8a29e1fca123 \
    python3 scripts/sync_git_diff_to_extracted.py --package system_ext "$work/inputs/system_ext.img"
./scripts/build_super.sh --module-fix "$work/inputs" "$work/super.img"
(cd "$work" && sha256sum --strict -c "$repo/manifests/module-fix-super.sha256")
printf '%s\n' "$work/super.img"
```

## Tests · Проверки

Run `python3 -B -m unittest discover -s tests` on Linux with Bubblewrap and unprivileged user namespaces. To run the same cases in QEMU user mode, set `OOS_SYSTEM` to the extracted system directory containing bin/sh and `OOS_RUNTIME` to the extracted com.android.runtime APEX payload. The test uses a stub KernelSU daemon and empty archives. It checks creation and preservation of directories, flags and hook calls. It does not test actual module installation.

Для запуска тестов нужны Bubblewrap и пользовательские пространства имён. Вариант с QEMU использует оболочку Android из OOS_SYSTEM и библиотеки распакованного APEX из OOS_RUNTIME. Тест проверяет логику установщика и вызовы обработчика. Реальные модули на телефоне он не устанавливает.
