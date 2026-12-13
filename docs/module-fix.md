# OxygenOS 13.1 · KernelSU module ownership

[English](#english) · [Русский](#русский)

## English

Alpha 2 for RMX3357 changes one script in `system_ext`. The early installer used to write its completion marker and ignore it on the next boot. Removing Hybrid Mount, NeoZygisk or Vector left an empty slot that the installer filled again. The revised script honours either completion marker and still calls the regular KernelSU post-fs-data hook. Fresh installs keep the original defaults. A factory reset clears both markers. This change does not uninstall existing modules.

The [installer](../partitions/system_ext/bin/ksu_module_installer.sh) runs with a mock KernelSU daemon and temporary data under [QEMU tests](../tests/test_provisioning.py). Tests cover initial setup, removed and disabled modules and completion of the late stage. Alpha 2 booted twice on hardware in Permissive mode. Removing a real module and checking two more boots remains untested.

## Русский

В Alpha 2 для RMX3357 изменён один скрипт в `system_ext`. Раньше при следующей загрузке установщик игнорировал собственную отметку и мог вернуть удалённые Hybrid Mount, NeoZygisk и Vector. Теперь он учитывает отметки обоих этапов установки и по-прежнему вызывает штатный обработчик KernelSU post-fs-data. При чистой установке сохраняется исходный набор модулей. Сброс данных очищает обе отметки. Уже установленные модули автоматически не удаляются.

В [тестах QEMU](../tests/test_provisioning.py) [установщик](../partitions/system_ext/bin/ksu_module_installer.sh) работает с заглушкой KernelSU и временным каталогом данных. Проверяем первую установку, удаление и отключение модулей, а также завершение позднего этапа. Alpha 2 дважды загрузилась на телефоне в Permissive. Удаление реального модуля с двумя последующими перезагрузками ещё не проверяли.

[Build / Сборка](../BUILD.md) · [Alpha 2](https://github.com/gimgiwer/oxygenos-13.1-realme-gt-neo-2t/releases/tag/v2026.12.13-alpha.2)
