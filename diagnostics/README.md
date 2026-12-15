# USB boot mode / Режим загрузки USB

Run `python3 diagnostics/boot_mode.py --watch 60` from the repository root with one USB-connected phone. Known Wi-Fi and emulator transports are ignored. It reports transitions between Android ADB, recovery, bootloader Fastboot and fastbootd. Fastboot mode is confirmed with the read-only `getvar is-userspace` response. A blank interval can mean USB is re-enumerating; it does not identify the cause of a hang. The script never reboots the phone, writes partitions or prints serial numbers.

Запустите `python3 diagnostics/boot_mode.py --watch 60` из корня репозитория, подключив один телефон по USB. Подключения по Wi-Fi и эмуляторы не учитываются. Скрипт различает ADB в Android, recovery, Fastboot загрузчика и fastbootd. Режим Fastboot определяется по ответу `getvar is-userspace`, а не по одному USB-идентификатору. Если устройство на время пропало, это ещё не доказывает зависание. Скрипт не перезагружает телефон, не меняет разделы и не печатает серийные номера.

For the firmware report collected in Android, see [collect.py](collect.py).
