# Source provenance / Происхождение исходников

[English](#english) | [Русский](#русский)

## English

- The donor baseline is OnePlus Nord 2T CPH2399, OxygenOS 13.1 build `CPH2399_11.C.30`. OnePlus, OPPO and Realme retain their rights in the firmware and vendor components. [Original donor OTA mirror](https://sourceforge.net/projects/oneplusrollback/files/OnePlus%20Nord%202T/OOS13_CPH2399_11_C.30_EEA/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip/download).
- The private port history starts at donor snapshot `23edf21` and adapted snapshot `2c47e65`. The December image corresponds to the working tree at `ef2f5db`. The public commits carry the applicable source, grouped by function.
- The EROFS timestamp fix came from `37e25b2`, after the pinned alpha image was built.
- The NeoCore phone test used a development kernel with the Hybrid Mount fix `e1a0d1d36` and ACCDET module fix `7010c6529`. Kernel and third-party project licences apply to those separate components.

### Licensing

The original code, build scripts, manifests and documentation by gimgiwer in this repository are offered under [GPL-3.0-or-later](LICENSE), including those already published in the alpha. Earlier copies distributed under MIT retain their MIT permissions. Vendor firmware, donor APKs, and other third-party materials retain their own terms in the distributed images.

## Русский

- Донор — OnePlus Nord 2T CPH2399 с OxygenOS 13.1 `CPH2399_11.C.30` для EEA. Права на заводскую прошивку и компоненты производителей принадлежат OnePlus, OPPO и Realme. [Зеркало исходного OTA](https://sourceforge.net/projects/oneplusrollback/files/OnePlus%20Nord%202T/OOS13_CPH2399_11_C.30_EEA/9087_sign_CPH2399_11_C_OTA_1300_all_81c2cf_01000100.zip/download).
- В закрытой истории исходный снимок донора начинается с `23edf21`, адаптированное дерево RMX3357 — с `2c47e65`. Декабрьский образ соответствует дереву на `ef2f5db`. Публичные исходники сгруппированы по назначению.
- Исправление дат файлов EROFS из `37e25b2` появилось после сборки декабрьского образа.
- На телефоне проверялось тестовое ядро NeoCore с исправлениями Hybrid Mount (`e1a0d1d36`) и ACCDET (`7010c6529`). На ядро и сторонние компоненты распространяются их собственные лицензии.

### Лицензия

Код, скрипты сборки, манифесты и документация gimgiwer в этом репозитории доступны по [GPL-3.0-or-later](LICENSE). Это касается и авторских материалов, уже опубликованных в альфа-выпуске. Для ранее распространённых копий сохраняются права, полученные по MIT. На заводскую прошивку, донорские APK и другие сторонние компоненты в распространяемых образах действуют их собственные условия.
