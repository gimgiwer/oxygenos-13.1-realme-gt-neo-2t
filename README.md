# OxygenOS 13.1 for Realme GT Neo 2T

[![OxygenOS 13.1](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/actions/workflows/firmware.yml/badge.svg?branch=main)](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/actions/workflows/firmware.yml) · [GPL-3.0-or-later](LICENSE) · [English](#english) | [Русский](#русский)

## English

**[Download Beta 1](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.14-beta.1)** · [Verify and install](BUILD.md#download-and-verify-the-image) · [Original firmware](PROVENANCE.md) · [Build from OTA](BUILD.md#english)

OxygenOS 13.1 for the Realme GT Neo 2T (RMX3357), adapted from the OnePlus Nord 2T (CPH2399, build `CPH2399_11.C.30`). This port is intended for testing. It changes the donor system to fit the Realme hardware and adds interface, media and customization features.

The download contains only `super`. Use a matching [NeoCore kernel and companion](https://github.com/gimgiwer/kernel-realme-gt-neo-2t). The [module installer fix](docs/module-fix.md) is included.

### Features compared with stock Realme firmware

- **Debloated setup** · Removes Chinese-market apps and services that are not needed for this port, including listed advertising and telemetry packages. First boot uses the European Google setup flow. Core Oplus services remain where OxygenOS needs them.
- **More user control** · Most optional preinstalled apps can be disabled or removed. Only the privileged permissions needed by system apps remain.
- **Unlocked system features** · Enables 120 Hz mode, GT Mode, OSIE video enhancement, dark mode for third-party apps, app cloning and additional user profiles. Some features depend on the target app or hardware support.
- **Keyboard and dialer** · Adds Russian T9 contact search. Gboard is configured for Pixel-style key feedback, vibration and Assistant voice typing. Some Google features need matching Google services.
- **Clock and launcher** · Adds clock seconds, compact clock layouts, Geist typography and launcher workspace presets. Clock styling is adjusted across the lock screen, Always-On Display, status bar and clock widgets.
- **Weather in clock widgets** · Adds weather information to the stock clock widgets, which do not include weather in their default layouts. The port also adapts the weather provider and uses separate day and night symbols with flat colored icons.
- **Fonts and emoji** · Uses Geist for sans-serif, Source Serif 4 for serif, JetBrains Mono for monospace and Apple Color Emoji for emoji. Font metadata is adjusted for apps that read font files directly.
- **Always-On Display and media** · Adds an offline clock scene and extends AOD media controls beyond the stock Spotify-only filter. Duplicate AOD media cards are reduced when the runtime hooks are active.
- **Sound and charging** · Keeps the Realme stereo speaker, Dolby Atmos and supported MediaTek Bluetooth audio paths. Adds a bit-perfect audio module and a Quick Settings charging-bypass tile for supported hardware.
- **Convenience and display** · Calibrates the in-display fingerprint area, enables double-tap-to-wake, volume-button flashlight and screen-attention settings, and adds launcher gestures. It enables background blur and removes the safe-volume warning dialog. Quick Settings spacing and touch targets are adjusted.
- **System behavior** · Includes Russian date and dialer resources, cleans duplicate bundled sound files, restores audio file tags and changes background-service settings to reduce delayed notifications. It also fixes a location-service retry loop.

### Before installing

The port is for the unlocked RMX3357. Back up your data, download all four parts and verify the assembled image before flashing. Prepare a stock image for recovery. [Download and verification](BUILD.md#download-and-verify-the-image) · [Device flashing notes](BUILD.md#test-on-rmx3357)

### Known issues

- The Alpha 2 image, also shipped in Beta 1, booted twice on RMX3357 after an in-place update with NeoCore Development in Permissive mode. SystemUI, root and 79 module hashes were checked. **Enforcing and removal of live modules remain untested on Alpha 2.**
- The Private Album hangs when moving a photo.
- Quick Settings can stutter, including at 120 Hz. Smooth 120 Hz operation is not confirmed.
- NFC and IPv6 hotspot need further testing. AOD media controls and lock-screen camera review need retesting with the release kernel setup.

[Report a bug](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/issues/new?template=bug_en.yml) · [Download collect.py](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/raw/refs/heads/main/diagnostics/collect.py)

On a computer with Python 3.11+ and ADB, connect one phone and authorize USB debugging. Reproduce the issue, then run `python3 collect.py` from the download directory. On Windows use `py -3 collect.py`. For Bluetooth audio, keep playback active. Review `report.json` inside the ZIP and attach it manually. The script needs no root and stores selected system fields and event counts. Raw logs, device names and addresses stay out of the ZIP. Missing values may indicate restricted access. Enter the exact ROM, kernel and companion versions in the form.

### Build and source

The [build guide](BUILD.md) covers GitHub Actions, local reproduction and rollback. The build uses two [factory firmware sources](PROVENANCE.md), tracked changes and a [binary input set](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/port-inputs). It does not download earlier releases.

### License

Original code, build scripts, manifests, and documentation by the project author are licensed under the GNU General Public License v3.0 or later ([LICENSE](LICENSE)). Alternative or commercial licensing terms are available upon request for portions owned by the project author. Please contact [gimgiwer](https://github.com/gimgiwer). Earlier copies distributed under MIT retain those permissions; OnePlus, OPPO, realme, and other third parties retain their rights in the firmware, apps, and assets (see [PROVENANCE.md](PROVENANCE.md)).

## Русский

**[Скачать Beta 1](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.14-beta.1)** · [Проверка и установка](BUILD.md#скачивание-и-проверка-образа) · [Заводские прошивки](PROVENANCE.md) · [Сборка из OTA](BUILD.md#русский)

OxygenOS 13.1 для Realme GT Neo 2T (RMX3357), перенесённая с OnePlus Nord 2T (CPH2399, сборка `CPH2399_11.C.30`) и адаптированная под оборудование Realme. Прошивка предназначена для тестирования. В ней изменена система донора и добавлены функции интерфейса, мультимедиа и настройки.

В выпуск входит только `super`. Нужны совместимые [ядро NeoCore и компаньон](https://github.com/gimgiwer/kernel-realme-gt-neo-2t) из одной сборки. В прошивку входит [исправление установщика модулей](docs/module-fix.md#русский).

### Отличия от заводской прошивки Realme

- **Удаление лишних предустановок** · Убраны китайские приложения и службы, не нужные этому порту, включая перечисленные пакеты рекламы и телеметрии. Первоначальная настройка проходит через европейский сценарий Google. Необходимые OxygenOS службы Oplus сохранены.
- **Контроль приложений** · Большинство необязательных предустановленных приложений можно отключить или удалить. Оставлены только привилегированные разрешения, необходимые системным приложениям.
- **Разблокированные функции системы** · Включены режим 120 Гц, GT Mode, улучшение видео OSIE, тёмная тема для сторонних приложений, клонирование приложений и дополнительные профили пользователей. Работа отдельных функций зависит от приложения и поддержки оборудования.
- **Клавиатура и звонилка** · Добавлен русский T9-поиск контактов. Gboard настроен на тактильный отклик, вибрацию и голосовой ввод Assistant в стиле Pixel. Для некоторых функций нужны соответствующие сервисы Google.
- **Часы и рабочий стол** · Добавлены секунды в часах, компактные варианты часов, шрифт Geist и варианты раскладки рабочего стола. Оформление часов изменено на экране блокировки, Always-On Display, в строке состояния и виджетах.
- **Погода в виджетах часов** · Погода добавлена в стандартные виджеты часов, в которых в исходной прошивке её нет. Погодный провайдер адаптирован для порта. Для дня и ночи используются отдельные плоские цветные значки.
- **Шрифты и эмодзи** · Для sans-serif используется Geist, для serif — Source Serif 4, для monospace — JetBrains Mono, для emoji — Apple Color Emoji. Метаданные шрифтов адаптированы для приложений, напрямую читающих файлы шрифтов.
- **Always-On Display и медиа** · Добавлена автономная сцена часов. Управление медиа на AOD расширено за пределы штатного ограничения Spotify. При активных runtime-хуках уменьшается дублирование карточек медиа.
- **Звук и зарядка** · Сохранены стереодинамики Realme, Dolby Atmos и поддерживаемые Bluetooth-аудиотракты MediaTek. Добавлен модуль bit-perfect audio и плитка обхода зарядки для оборудования с нужной поддержкой.
- **Экран и удобство** · Откалибрована область подэкранного сканера отпечатка, включены двойное касание для пробуждения, фонарик кнопкой громкости и удержание экрана включённым при взгляде. Добавлены жесты рабочего стола, размытие окон и отключено предупреждение об ограничении громкости. Изменены отступы и зоны нажатия панели быстрых настроек.
- **Системные настройки** · Добавлены русские форматы даты и ресурсы звонилки, удалены дубли встроенных звуков, восстановлены аудиотеги и изменены фоновые службы для уменьшения задержек уведомлений. Исправлен цикл повторных запусков службы геолокации.

### Перед установкой

Прошивка рассчитана на RMX3357 с разблокированным загрузчиком. Сделайте резервную копию данных, скачайте все четыре части и проверьте собранный образ перед прошивкой. Подготовьте заводской образ для отката. [Скачивание и проверка образа](BUILD.md#скачивание-и-проверка-образа) · [Прошивка на RMX3357](BUILD.md#проверка-на-rmx3357)

### Известные проблемы

- В Beta 1 используется тот же образ, что и в Alpha 2. После обновления до Alpha 2 без очистки данных RMX3357 дважды загрузился с NeoCore Development в режиме Permissive. Проверены SystemUI, root и хеши 79 модулей. **Режим Enforcing и удаление реальных модулей на Alpha 2 пока не проверяли.**
- При переносе фотографии зависает личный альбом.
- Панель быстрых настроек может подёргиваться, в том числе при 120 Гц. Плавность интерфейса на 120 Гц не подтверждена.
- NFC и IPv6-точку доступа нужно дополнительно проверить. Управление медиа на AOD и камеру с экрана блокировки нужно повторно проверить с конфигурацией ядра для релиза.

[Сообщить об ошибке](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/issues/new?template=bug_ru.yml) · [Скачать collect.py](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/raw/refs/heads/main/diagnostics/collect.py)

Подключите один телефон к компьютеру с Python 3.11+ и ADB и разрешите отладку по USB. Воспроизведите проблему и в каталоге загрузки выполните `python3 collect.py`, в Windows — `py -3 collect.py`. При проблемах со звуком Bluetooth оставьте воспроизведение включённым. Проверьте `report.json` внутри ZIP и прикрепите архив вручную. Скрипт работает без root и сохраняет выбранные параметры системы и счётчики событий. Полные журналы, имена устройств и адреса в ZIP не попадают. Часть значений может быть недоступна. Точные версии прошивки, ядра и компаньона укажите в форме.

### Сборка и исходники

В [инструкции](BUILD.md#русский) описаны GitHub Actions, локальная сборка и откат. Сборщик использует [две заводские прошивки](PROVENANCE.md), изменения из Git и [бинарные файлы порта](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/port-inputs). Скачивать предыдущие выпуски не нужно.

### Лицензия

Оригинальный код, сборочные скрипты, манифесты и документация автора проекта распространяются под лицензией GNU General Public License v3.0 или более поздней версии ([LICENSE](LICENSE)). Для частей, принадлежащих автору проекта, по запросу доступны альтернативные или коммерческие условия лицензирования — свяжитесь с [gimgiwer](https://github.com/gimgiwer). Ранее распространённые копии сохраняют права по MIT; права на компоненты прошивки, приложения и сторонние материалы остаются у OnePlus, OPPO, realme и других правообладателей (см. [PROVENANCE.md](PROVENANCE.md)).

## Repository map / Структура репозитория

| Path | Contents / Содержимое |
| --- | --- |
| [partitions](partitions) | Text files overlaid on the donor partitions · Изменённые файлы разделов |
| [staging](staging) | Android overlay resources · Ресурсы оверлеев |
| [modules](modules) · [tools](tools) | Font and clock hook, charging tile · Хук шрифтов и часов, плитка зарядки |
| [scripts](scripts) · [manifests](manifests) | Active build scripts and pinned inputs · Сборочные скрипты и контрольные суммы |
| [tests](tests) | OTA manifests, module provisioning and release checks · Проверки OTA, установки модулей и публикации |
| [archive/november](archive/november) | Historical files only. Do not run the old flashers · Архив. Старые прошивальщики не запускать |
