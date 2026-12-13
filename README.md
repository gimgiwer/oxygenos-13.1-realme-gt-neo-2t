# OxygenOS 13.1 for Realme GT Neo 2T

[English](#english) | [Русский](#русский)

## English

[Experimental module fix](docs/module-fix.md) · The local build preserves module removals across reboots by design. Device testing is pending. The Alpha download below is unchanged.

OxygenOS 13.1 for the Realme GT Neo 2T (RMX3357), adapted from the OnePlus Nord 2T (CPH2399, build `CPH2399_11.C.30`). This is an alpha release for testers. It changes the donor system to fit the Realme hardware and adds interface, media and customization features.

Download the tested `super` image from [alpha release v2026.12.12-alpha.1](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1). Join its four parts and verify the image by following the [download guide](BUILD.md#download-and-verify-the-alpha). The original [OnePlus Nord 2T donor OTA](https://sourceforge.net/projects/oneplusrollback/files/OnePlus%20Nord%202T/OOS13_CPH2399_11_C.30_EEA/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip/download) is available separately. The [NeoCore kernel](https://github.com/gimgiwer/kernel-realme-gt-neo-2t) is maintained in its own repository. The alpha release contains `super`, so use a compatible boot image and companion from the kernel release instructions.

### Features compared with stock Realme firmware

- **Debloated setup:** Removes Chinese-market apps and services that are not needed for this port, including listed advertising and telemetry packages. First boot uses the European Google setup flow. Core Oplus services remain where OxygenOS needs them.
- **More user control:** Most optional preinstalled apps can be disabled or removed. Only the privileged permissions needed by system apps remain.
- **Unlocked system features:** Enables 120 Hz mode, GT Mode, OSIE video enhancement, dark mode for third-party apps, app cloning and additional user profiles. Some features depend on the target app or hardware support.
- **Keyboard and dialer:** Adds Russian T9 contact search. Gboard is configured for Pixel-style key feedback, vibration and Assistant voice typing. Some Google features need matching Google services.
- **Clock and launcher:** Adds clock seconds, compact clock layouts, Geist typography and launcher workspace presets. Clock styling is adjusted across the lock screen, Always-On Display, status bar and clock widgets.
- **Weather in clock widgets:** Adds weather information to the stock clock widgets, which do not include weather in their default layouts. The port also adapts the weather provider and uses separate day and night symbols with flat colored icons.
- **Fonts and emoji:** Uses Geist for sans-serif, Source Serif 4 for serif, JetBrains Mono for monospace and Apple Color Emoji for emoji. Font metadata is adjusted for apps that read font files directly.
- **Always-On Display and media:** Adds an offline clock scene and extends AOD media controls beyond the stock Spotify-only filter. Duplicate AOD media cards are reduced when the runtime hooks are active.
- **Sound and charging:** Keeps the Realme stereo speaker, Dolby Atmos and supported MediaTek Bluetooth audio paths. Adds a bit-perfect audio module and a Quick Settings charging-bypass tile for supported hardware.
- **Convenience and display:** Calibrates the in-display fingerprint area, enables double-tap-to-wake, volume-button flashlight and screen-attention settings, and adds launcher gestures. It enables background blur and removes the safe-volume warning dialog. Quick Settings spacing and touch targets are adjusted.
- **System behavior:** Includes Russian date and dialer resources, cleans duplicate bundled sound files, restores audio file tags and changes background-service settings to reduce delayed notifications. It also fixes a location-service retry loop.

### Before installing

The alpha is for the unlocked RMX3357. Back up your data, download all four parts and verify the assembled image before flashing. Prepare a stock image for recovery. [Download and verification](BUILD.md#download-and-verify-the-alpha) · [Device flashing notes](BUILD.md#test-on-rmx3357)

### Known issues

- This is an alpha. The tested image boots with the NeoCore development kernel in Permissive mode. Enforcing mode reached Android, but KernelSU did not apply the companion update and Vector hooks were unavailable.
- The Private Album hangs when moving a photo.
- Quick Settings can stutter, including at 120 Hz. Smooth 120 Hz operation is not confirmed.
- NFC and IPv6 hotspot need further testing. AOD media controls and lock-screen camera review need retesting with the release kernel setup.

Report issues with the device model, ROM and kernel versions, steps to reproduce and a short log with personal data removed in [GitHub Issues](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/issues).

### Build and source

The repository contains source for the font and clock hook, charging tile, partition assembly tools and build manifests. Reproducing the published `super` also requires prepared partition images listed in the [build guide](BUILD.md); the public source tree cannot regenerate every partition from the donor OTA alone. Original project materials are offered under [GPL-3.0-or-later](LICENSE). Donor firmware and third-party components keep their own terms, as described in [source provenance](PROVENANCE.md#licensing).

## Русский

[Исправление установки модулей](docs/module-fix.md) · Локальная тестовая сборка учитывает удаление модулей KernelSU. Проверка на телефоне ещё предстоит. В скачиваемой Alpha этой правки нет.

OxygenOS 13.1 для Realme GT Neo 2T (RMX3357), перенесённая с OnePlus Nord 2T (CPH2399, сборка `CPH2399_11.C.30`) и адаптированная под оборудование Realme. Это альфа-версия для тестирования. В ней изменена система донора и добавлены функции интерфейса, мультимедиа и настройки.

Проверенный образ `super` доступен в [альфа-релизе v2026.12.12-alpha.1](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.12-alpha.1). Объедините четыре части и проверьте образ по [инструкции](BUILD.md#скачивание-и-проверка-альфа-версии). Исходный [OTA OnePlus Nord 2T](https://sourceforge.net/projects/oneplusrollback/files/OnePlus%20Nord%202T/OOS13_CPH2399_11_C.30_EEA/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip/download) доступен отдельно. Ядро [NeoCore](https://github.com/gimgiwer/kernel-realme-gt-neo-2t) ведётся в отдельном репозитории. В альфа-релиз входит `super`, поэтому для прошивки нужны совместимые boot-образ и модуль-компаньон согласно инструкции к релизу ядра.

### Отличия от заводской прошивки Realme

- **Удаление лишних предустановок:** Убраны китайские приложения и службы, не нужные этому порту, включая перечисленные пакеты рекламы и телеметрии. Первоначальная настройка проходит через европейский сценарий Google. Необходимые OxygenOS службы Oplus сохранены.
- **Контроль приложений:** Большинство необязательных предустановленных приложений можно отключить или удалить. Оставлены только привилегированные разрешения, необходимые системным приложениям.
- **Разблокированные функции системы:** Включены режим 120 Гц, GT Mode, улучшение видео OSIE, тёмная тема для сторонних приложений, клонирование приложений и дополнительные профили пользователей. Работа отдельных функций зависит от приложения и поддержки оборудования.
- **Клавиатура и звонилка:** Добавлен русский T9-поиск контактов. Gboard настроен на тактильный отклик, вибрацию и голосовой ввод Assistant в стиле Pixel. Для некоторых функций нужны соответствующие сервисы Google.
- **Часы и рабочий стол:** Добавлены секунды в часах, компактные варианты часов, шрифт Geist и варианты раскладки рабочего стола. Оформление часов изменено на экране блокировки, Always-On Display, в строке состояния и виджетах.
- **Погода в виджетах часов:** Погода добавлена в стандартные виджеты часов, в которых в исходной прошивке её нет. Погодный провайдер адаптирован для порта. Для дня и ночи используются отдельные плоские цветные значки.
- **Шрифты и эмодзи:** Для sans-serif используется Geist, для serif — Source Serif 4, для monospace — JetBrains Mono, для emoji — Apple Color Emoji. Метаданные шрифтов адаптированы для приложений, напрямую читающих файлы шрифтов.
- **Always-On Display и медиа:** Добавлена автономная сцена часов. Управление медиа на AOD расширено за пределы штатного ограничения Spotify. При активных runtime-хуках уменьшается дублирование карточек медиа.
- **Звук и зарядка:** Сохранены стереодинамики Realme, Dolby Atmos и поддерживаемые Bluetooth-аудиотракты MediaTek. Добавлен модуль bit-perfect audio и плитка обхода зарядки для оборудования с нужной поддержкой.
- **Экран и удобство:** Откалибрована область подэкранного сканера отпечатка, включены двойное касание для пробуждения, фонарик кнопкой громкости и удержание экрана включённым при взгляде. Добавлены жесты рабочего стола, размытие окон и отключено предупреждение об ограничении громкости. Изменены отступы и зоны нажатия панели быстрых настроек.
- **Системные настройки:** Добавлены русские форматы даты и ресурсы звонилки, удалены дубли встроенных звуков, восстановлены аудиотеги и изменены фоновые службы для уменьшения задержек уведомлений. Исправлен цикл повторных запусков службы геолокации.

### Перед установкой

Альфа рассчитана на RMX3357 с разблокированным загрузчиком. Сделайте резервную копию данных, скачайте все четыре части и проверьте собранный образ перед прошивкой. Подготовьте заводской образ для отката. [Скачивание и проверка образа](BUILD.md#скачивание-и-проверка-альфа-версии) · [Прошивка на RMX3357](BUILD.md#проверка-на-rmx3357)

### Известные проблемы

- Это альфа-версия. Проверенный образ загружается с тестовым ядром NeoCore в режиме Permissive. В режиме Enforcing Android загрузился, но KernelSU не применил обновление компаньона и хуки Vector не работали.
- При переносе фотографии зависает личный альбом.
- Панель быстрых настроек может подёргиваться, в том числе при 120 Гц. Плавность интерфейса на 120 Гц не подтверждена.
- NFC и IPv6-точку доступа нужно дополнительно проверить. Управление медиа на AOD и камеру с экрана блокировки нужно повторно проверить с конфигурацией ядра для релиза.

Об ошибках сообщайте в [GitHub Issues](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/issues), указывая модель устройства, версии прошивки и ядра, шаги воспроизведения и короткий журнал без личных данных.

### Сборка и исходники

В репозитории опубликованы исходники хука шрифтов и часов, плитки зарядки, инструменты сборки разделов и манифесты. Для воспроизведения опубликованного `super` нужны подготовленные образы разделов из [инструкции по сборке](BUILD.md). Публичный сборщик не восстанавливает все разделы только из донорского OTA. Авторские материалы проекта распространяются по [GPL-3.0-or-later](LICENSE). Для донорской прошивки и сторонних компонентов действуют их собственные условия, описанные в [происхождении исходников](PROVENANCE.md#лицензия).

## Repository map / Структура репозитория

| Path | Contents / Содержимое |
| --- | --- |
| [partitions](partitions) | Text files overlaid on the donor partitions · Изменённые файлы разделов |
| [staging](staging) | Android overlay resources · Ресурсы оверлеев |
| [modules](modules) · [tools](tools) | Font and clock hook, charging tile · Хук шрифтов и часов, плитка зарядки |
| [scripts](scripts) · [manifests](manifests) | Active build scripts and pinned inputs · Сборочные скрипты и контрольные суммы |
| [tests](tests) | Offline module provisioning tests · Проверки установки модулей |
| [archive/november](archive/november) | Historical files only. Do not run the old flashers · Архив. Старые прошивальщики не запускать |

The [Alpha overlay manifest](manifests/alpha.1-overlay.sha256) describes the 1,246 text files at `8282b27`. The [external file list](manifests/alpha.1-external.sha256) records 41 binary dependencies from the local development snapshot. It is a partial inventory. The [build guide](BUILD.md) identifies the 15 complete images required for assembly. Vendor files and third-party assets retain their original rights and notices.

[Манифест Alpha](manifests/alpha.1-overlay.sha256) соответствует 1 246 текстовым файлам коммита `8282b27`. В [списке внешних компонентов](manifests/alpha.1-external.sha256) указаны хеши 41 двоичного файла из локальной истории. Это частичный список. Для сборки нужны 15 подготовленных образов из [инструкции](BUILD.md). Права на сторонние файлы и ресурсы сохраняются за их владельцами.
