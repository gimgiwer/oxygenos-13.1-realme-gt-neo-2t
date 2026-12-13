# OxygenOS 13.1 Port for Realme GT Neo 2T (RMX3357)

> Historical notes · Архивные заметки. [Current build / Актуальная сборка](../BUILD.md)

Structured diff repository tracking the porting of OxygenOS 13.1 from donor OnePlus Nord 2T (CPH2399, Project 21881) to target device Realme GT Neo 2T (RMX3357 / MT6893 Dimensity 1200).

## Repository Commit Structure
1. `chore(donor)`: Import pristine stock baseline from OxygenOS 13.1 CPH2399 (initial configuration state).
2. `feat(debloat)`: Remove telemetry, crash loggers, analytics, and redundant regional packages.
3. `feat(l10n)`: Apply English localization, clean Chinese defaults, and integrate system font enhancements.
4. `fix(telephony)`: Merge APN configurations, enable carrier profiles (VoLTE, VoWiFi, 5G-SA).
5. `feat(device)`: Adapt overlays, model properties, and hardware quirks for RMX3357 (FOD, 120Hz display, DC dimming, SuperDart 65W).
6. `fix(selinux)`: Synchronize donor sepolicy and permissions.
7. `fix(framework)`: Patch PMS signature verification and restore authentic system UI settings.
8. `ci(build)`: Include pipeline scripts and automation tools.

## Hardware & Architecture Specs
- **SoC**: MediaTek MT6893 (Dimensity 1200), Cortex-A78 + Cortex-A55, ARMv8.2-A (aarch64)
- **Filesystem**: EROFS with lz4hc compression across dynamic partitions
- **Super Image**: 10,200,547,328 bytes (sparse, alignment 512 KiB)
- **Watchdog MMIO**: `0x10007000` (TOPRGU/WDT)
- **Haptics**: AAC Z-axis LRA (Awinic AW8697 at I2C3 0x5A, f0 = 234.2 Hz)
