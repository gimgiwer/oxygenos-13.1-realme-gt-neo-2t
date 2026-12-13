# OxygenOS 13.1 Architecture & Hardware Adaptation Details

> Historical notes · Архивные заметки. [Current build / Актуальная сборка](../BUILD.md)

## Device Topology
- Target Device: Realme GT Neo 2T (RMX3357 / RE5469)
- Donor Device: OnePlus Nord 2T (CPH2399 / Project 21881)
- Platform: MediaTek MT6893 (Dimensity 1200), Cortex-A78 + Cortex-A55, ARMv8.2-A

## Hardware Registers & Subsystems
### 1. Watchdog Timer (TOPRGU / WDT)
- Base MMIO: `0x10007000`
- Registers:
  * `WDT_MODE (0x00)`: Bit 0 = `WDT_MODE_EN`, Bit 4 = `WDT_MODE_AUTO_START`, Key = `0x22000000`
  * `WDT_LENGTH (0x04)`: Timeout interval, Key = `0x8`
  * `WDT_RST (0x08)`: Reload register, Key = `0x1971`
  * `WDT_SWRST (0x14)`: Software reset, Key = `0x1209`
  * `WDT_SWSYSRST (0x18)`: System software reset, Key = `0x88000000`
- Char device: `/dev/watchdog` (Major 10, Minor 130)
- Keepalive IOCTL: `WDIOC_KEEPALIVE` (`0x80045705`)

### 2. Haptics (Linear Resonant Actuator)
- Actuator: AAC Technologies Z-axis LRA
- Driver IC: Awinic AW8697 (`device_id: 832`)
- Bus: I2C-3 at MMIO `0x11cb0000`, 7-bit address `0x5A`
- Calibration: f0 = 234.2 Hz, coil resistance = 11.62 Ohm, vmax = 0x0d
- Waveform calibration: `/odm/firmware/aw8697_vibrator_remain_12_RTP_56_234Hz.bin`
- HAL: `vendor.oplus.hardware.lmvibrator@1.0-service`

### 3. Display Subsystem
- Panel: Samsung AMOLED 120Hz E4
- Calibration: Samsung 1024-step exponential brightness curve (`display_brightness_config_samsung1024.xml`)
- HBM Noise Calibration: `/system/etc/HBMNoiseTable` and `/product/etc/HBMNoiseTable`

### 4. Partition Geometry (Monolithic Super Image)
- Size: 10,200,547,328 bytes (sparse EROFS + lz4hc)
- Dynamic Partitions (15):
  system, system_ext, product, vendor, odm, my_product, my_stock, my_manifest,
  my_carrier, my_region, my_engineering, my_company, my_heytap, my_preload, my_bigball.
