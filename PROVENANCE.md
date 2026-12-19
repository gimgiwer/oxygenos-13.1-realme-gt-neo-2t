# OxygenOS 13.1 · Firmware sources / Исходные прошивки

[English](#english) | [Русский](#русский) · [Build / Сборка](BUILD.md) · [JSON](manifests/ota/sources.json)

| Device / Устройство | Build / Версия | ZIP, bytes / байты | Download / Скачать | SHA-256 |
| --- | --- | ---: | --- | --- |
| OnePlus Nord 2T | CPH2399_11.C.30 EEA | 4 939 227 397 | [OnePlus](https://oxygenos.oneplus.net/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip) · [SourceForge](https://sourceforge.net/projects/oneplusrollback/files/OnePlus%20Nord%202T/OOS13_CPH2399_11_C.30_EEA/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip/download) | [ZIP](manifests/ota/oneplus-zip.sha256) · [13 images](manifests/ota/oneplus.sha256) |
| realme GT Neo 2T | RMX3357_11.F.28_3280_202410211614 · 13.1.0.500(CN01) | 7 015 522 956 | [realme CN](https://gauss-otacostmanual-cn.allawnfs.com/remove-80f4a4d6702f726268b3a13959b6a2a8/component-ota/24/10/22/a00f8dd716474ff98ed55bff105c2ad7.zip) · [4PDA](https://4pda.to/forum/index.php?showtopic=1034330&st=22240#entry138846845) | [ZIP](manifests/ota/realme-zip.sha256) · [7 images](manifests/ota/realme.sha256) |

## English

The OnePlus ZIP contains `payload.bin`. The realme ZIP uses Brotli-compressed block data and v4 transfer lists. [The block reader](scripts/realme_blocks.py) handles full updates and rejects incremental operations.

The OnePlus URL did not resolve during validation. The ZIP from SourceForge matched all 13 donor partition hashes. All seven images from the Chinese CDN matched the local factory backup by SHA-256. The forum post records where the link came from. Both archives are build inputs. Install only the [RMX3357 port](BUILD.md#download-and-verify-the-image) with a compatible kernel.

### Where each file comes from

1. OnePlus supplies the base for 11 rebuilt EROFS partitions and two unchanged images, `my_company` and `my_engineering`.
2. realme supplies `vendor` and `odm` unchanged plus [1,267 files](manifests/ota/stock-files.sha256) used at 1,379 paths. The [stock fallback](manifests/ota/stock-kit.sha256) was prepared from a local factory image. Both routes check the same bytes before use.
3. [changes.json](manifests/ota/changes.json) records removals, directories, links and copies. `move` refers to original donor paths, `stock` to realme paths and `external` to SHA-256 keys. [port-inputs](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/port-inputs) supplies 352 distinct binary files for 721 paths, including APKs. These were preserved from the port. Their individual upstream origins are not all known. [Part checksums](manifests/ota/port-inputs.sha256)
4. [The overlay](manifests/ota/overlay.sha256) supplies 1,246 tracked files. [UUIDs and timestamps](manifests/ota/erofs.txt) fix the filesystem metadata. Compare [15 images](manifests/module-fix-partitions.sha256) and the [final sparse image](manifests/module-fix-super.sha256) before distribution.

### Licensing

Original code, manifests and documentation by gimgiwer are available under [GPL-3.0-or-later](LICENSE). Alternative or commercial licensing terms are available upon request for portions owned by the project author. Please contact [gimgiwer](https://github.com/gimgiwer). Earlier copies distributed under MIT retain those permissions. OnePlus, OPPO, realme and other third parties retain their rights in the firmware, apps and other assets.

## Русский

В архиве OnePlus лежит `payload.bin`. В архиве realme лежат сжатые Brotli блоки и таблицы размещения версии 4. [Скрипт распаковки](scripts/realme_blocks.py) поддерживает полные обновления и отклоняет инкрементальные.

При проверке домен OnePlus не разрешался. В архиве с SourceForge совпали хеши всех 13 нужных разделов. Все семь образов с китайского сервера realme совпали с локальной заводской копией по SHA-256. На 4PDA сохранилось сообщение с адресом архива. Для установки используйте [порт для RMX3357](BUILD.md#скачивание-и-проверка-образа) и совместимое ядро. Заводские архивы нужны для сборки.

### Откуда берутся файлы

1. Из OxygenOS берём основу для 11 пересобираемых разделов EROFS. Ещё два раздела, `my_company` и `my_engineering`, переносим без изменений.
2. Из стока realme берём целиком `vendor` и `odm`, а также [1 267 файлов](manifests/ota/stock-files.sha256) для 1 379 путей. [Резервный набор](manifests/ota/stock-kit.sha256) получен из локального заводского образа. В обоих случаях сборщик сверяет содержимое по одним и тем же хешам.
3. В [changes.json](manifests/ota/changes.json) перечислены удаления, каталоги, ссылки и копии. Поле `move` указывает на путь в OxygenOS, `stock` на путь в стоке realme, `external` на SHA-256 файла из [port-inputs](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/port-inputs). Для 721 пути нужны 352 уникальных бинарных файла, в том числе APK. Они сохранены из порта. Первоисточник части файлов неизвестен. [Контрольные суммы частей](manifests/ota/port-inputs.sha256)
4. Из Git накладываем [1 246 файлов](manifests/ota/overlay.sha256). Для EROFS фиксируем [UUID и время](manifests/ota/erofs.txt). Перед публикацией сверяем [15 образов](manifests/module-fix-partitions.sha256) и [итоговый sparse-образ](manifests/module-fix-super.sha256).

### Лицензия

Авторский код, манифесты и документация gimgiwer доступны по [GPL-3.0-or-later](LICENSE). Для частей, принадлежащих автору проекта, по запросу доступны альтернативные или коммерческие условия лицензирования — свяжитесь с [gimgiwer](https://github.com/gimgiwer). Ранее распространённые копии сохраняют права по MIT. Права на компоненты прошивки, приложения и другие сторонние материалы остаются у OnePlus, OPPO, realme и других правообладателей.

## Tools / Инструменты

[payload-dumper-go](https://github.com/ssut/payload-dumper-go/tree/c3a50ba8d784) · [erofs-utils](https://git.kernel.org/pub/scm/linux/kernel/git/xiang/erofs-utils.git/) · [Android lpmake](https://android.googlesource.com/platform/system/extras/+/refs/heads/main/partition_tools/) · [NeoCore](https://github.com/gimgiwer/kernel-realme-gt-neo-2t)
