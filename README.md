# OxygenOS 13.1 · Realme GT Neo 2T

[English](#english) | [Русский](#русский)

## English

This alpha is for the Realme GT Neo 2T (**RMX3357**). The port is based on OxygenOS 13.1 from the OnePlus Nord 2T (**CPH2399**, donor build `CPH2399_11.C.30`). This repository contains the port's assembly tools and app sources. The [alpha release](https://github.com/gimgiwer/firmware-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1) includes the tested sparse super image in four parts. See the [build guide](BUILD.md#download-and-verify-the-alpha) for reassembly and verification. The original CPH2399 package is available from the [donor OTA mirror](https://sourceforge.net/projects/oneplusrollback/files/OnePlus%20Nord%202T/OOS13_CPH2399_11_C.30_EEA/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip/download).

The December test image booted on RMX3357 with the NeoCore development Permissive boot and companion. Hybrid Mount completed three overlays. The Private Album does not accept photos in this build. The Enforcing boot reached Android, but KernelSU did not apply the staged companion and Vector hooks were missing. The [kernel project](https://github.com/gimgiwer/kernel-realme-gt-neo-2t) is maintained separately.

If you test the build and hit a bug, [open an issue](https://github.com/gimgiwer/firmware-realme-gt-neo-2t/issues/new). Include the firmware version, boot image variant, active modules, reproduction steps and a short log with personal data removed.

The original code, build scripts, manifests and documentation by gimgiwer are available under [GPL-3.0-or-later](LICENSE). See [scope and earlier releases](PROVENANCE.md#licensing).

## Русский

Альфа для Realme GT Neo 2T (**RMX3357**) на базе OxygenOS 13.1 от OnePlus Nord 2T (**CPH2399**, сборка `CPH2399_11.C.30`). В репозитории есть сборщик образа и исходники приложений порта. Проверенный образ super доступен в четырёх частях в [альфа-релизе](https://github.com/gimgiwer/firmware-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1). Как объединить части и проверить образ, описано в [инструкции](BUILD.md#скачивание-и-проверка-альфа-версии). Исходный пакет CPH2399 доступен на [зеркале донорской прошивки](https://sourceforge.net/projects/oneplusrollback/files/OnePlus%20Nord%202T/OOS13_CPH2399_11_C.30_EEA/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip/download).

Декабрьский образ загрузился на RMX3357 с тестовым ядром NeoCore в режиме Permissive и модулем-компаньоном. Hybrid Mount успешно смонтировал три каталога. В этой сборке личный альбом не принимает фотографии. В режиме Enforcing Android загрузился, но KernelSU не применил обновление компаньона и хуки Vector не заработали. [Ядро](https://github.com/gimgiwer/kernel-realme-gt-neo-2t) ведётся отдельно.

Если при тестировании найдёте ошибку, [создайте отчёт об ошибке](https://github.com/gimgiwer/firmware-realme-gt-neo-2t/issues/new). Укажите версию прошивки, вариант образа ядра, активные модули и шаги воспроизведения. Приложите короткий журнал без личных данных.

Авторский код, скрипты сборки, манифесты и документация gimgiwer доступны по [GPL-3.0-or-later](LICENSE). [Область действия и прежние выпуски](PROVENANCE.md#лицензия).
