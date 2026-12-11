# OxygenOS 13.1 for Realme GT Neo 2T

[English](#english) | [Русский](#русский)

## English

This alpha is for the Realme GT Neo 2T (**RMX3357**). The port is based on OxygenOS 13.1 from the OnePlus Nord 2T (**CPH2399**, donor build `CPH2399_11.C.30`). This repository contains the port's assembly tools and app sources. Testing the whole firmware requires the 15 prepared partition images listed in the [build guide](BUILD.md). Those images must come from your own workspace.

The December test image booted on RMX3357 with the NeoCore development Permissive boot and companion. Hybrid Mount completed three overlays. The Private Album does not accept photos in this build. The Enforcing boot reached Android, but KernelSU did not apply the staged companion and Vector hooks were missing. The [kernel project](https://github.com/gimgiwer/kernel-realme-gt-neo-2t) is maintained separately.

If you test the build and hit a bug, [open an issue](https://github.com/gimgiwer/firmware-realme-gt-neo-2t/issues/new). Include the firmware version, boot image variant, active modules, reproduction steps and a short log with personal data removed.

## Русский

Альфа для Realme GT Neo 2T (**RMX3357**) на базе OxygenOS 13.1 от OnePlus Nord 2T (**CPH2399**, сборка `CPH2399_11.C.30`). В репозитории есть сборщик образа и исходники приложений порта. Для проверки всей прошивки нужны 15 подготовленных образов из [инструкции по сборке](BUILD.md). Их нужно взять из своей рабочей копии.

Декабрьский образ загрузился на RMX3357 с тестовым ядром NeoCore Permissive и компаньоном. Hybrid Mount смонтировал три каталога. В этой сборке личный альбом не принимает фотографии. В режиме Enforcing Android загрузился, но KernelSU не применил обновление компаньона и хуки Vector не заработали. [Ядро](https://github.com/gimgiwer/kernel-realme-gt-neo-2t) ведётся отдельно.

Если при тестировании найдёте ошибку, [откройте issue](https://github.com/gimgiwer/firmware-realme-gt-neo-2t/issues/new). Укажите версию прошивки, вариант boot-образа, активные модули и шаги воспроизведения. Приложите короткий журнал без личных данных.
