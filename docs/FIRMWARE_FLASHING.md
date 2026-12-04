# Flashing the ESP32 firmware

## 1. Arduino IDE and ESP32 core

1. Install **Arduino IDE 2.x**.
2. Open **File -> Preferences -> Additional boards manager URLs** and add:

   ```
   https://espressif.github.io/arduino-esp32/package_esp32_index.json
   ```

3. Open **Tools -> Board -> Boards Manager**, search `esp32` by Espressif and
   install it. The code targets Arduino-ESP32 2.0.x; 3.x should work for the
   BLE API used here but was **not verified** while writing this project.
4. Select **Tools -> Board -> ESP32 Arduino -> ESP32 Dev Module**.
5. Set **Upload Speed** 921600 (or 115200 if uploads fail), **Flash Size**
   4 MB, **Partition Scheme** Default 4MB with spiffs.

No custom partition table is required.

## 2. Libraries

Install through **Tools -> Manage Libraries**:

| Library | Author | Version |
| --- | --- | --- |
| SparkFun MAX3010x Pulse and Proximity Sensor Library | SparkFun | latest |
| ArduinoJson | Benoit Blanchon | 6.x or 7.x |

The BLE library (`BLEDevice`), `Wire`, `Preferences` and `math` ship with the
ESP32 core and need no installation.

The firmware includes `heartRate.h` and `spo2_algorithm.h`, which are part of
the SparkFun library. If they are not found, reinstall that library and make
sure the sketch is built for an ESP32 board.

## 3. Open and verify the sketch

Open `firmware/eldercare_one/eldercare_one.ino`. Click **Verify** (check mark).
The first compile takes a few minutes. Warnings about unused variables are
harmless; errors are not.

Required board settings:

- Board: ESP32 Dev Module
- Port: the COM port shown when the board is plugged in
- Upload Speed: 921600 (fallback 115200)

## 4. Upload

1. Connect the ESP32 by USB.
2. If the port does not appear, install the CP210x or CH340 USB driver for your
   board.
3. Click **Upload**. If it stalls at `Connecting...`, hold the **BOOT** button
   until writing starts, then release.
4. Open **Tools -> Serial Monitor**, set **115200 baud**. Expected output:

   ```
   ElderCare One starting
   MAX30102: ready
   MPU6050: ready
   BLE advertising as ELDERCARE_ONE
   ```

   `NOT FOUND` means check that sensor's power and I2C wiring. The firmware
   keeps running so the motion path can still be tested, but readings will be
   missing.

## 5. Confirm over BLE

1. In the app open **Device** and tap **Scan**. `ELDERCARE_ONE` should appear
   within a few seconds.
2. Connect. Green LED turns on; the connection label shows Connected.
3. Wait for status diagnostics: firmware `1.0.0`, protocol `1.1`, both sensors
   reported.
4. Use **Test red LED**, **Test green LED** and **Test vibration**. Each should
   act for about a second and log an acknowledgement.
5. Wait for live values on Home/Health. Place a fingertip gently on the
   MAX30102; heart rate needs several beats, SpO2 needs a few seconds of stable
   signal.
6. Press the SOS button. The app should raise the emergency screen, the red LED
   should blink and the motor should run until acknowledged or cancelled.

## 6. Reflashing and configuration

- Motion thresholds set from **Settings -> Fall sensitivity** are sent as
  `SET_MOTION_CONFIG` and persisted in ESP32 NVS. A full flash erase
  (`esptool erase_flash`) resets them to 2.1 g / 2.0 g per sample.
- Firmware version is reported in status; bump `FIRMWARE_VERSION` when you
  change behaviour.

## 7. Common problems

| Problem | Likely cause | Fix |
| --- | --- | --- |
| `Connecting........_____` forever | Wrong port or missing driver | Reinstall USB driver, hold BOOT during upload |
| Compile error: `MAX30105.h` not found | Library missing | Install SparkFun MAX3010x library |
| Compile error: `spo2_algorithm.h` | Library incomplete | Reinstall library; confirm examples compile |
| `max30102: NOT FOUND` | Wiring or power | Check 3V3, GND, SDA 21, SCL 22, pull-ups |
| `mpu6050: NOT FOUND` | Address or wiring | AD0 low for 0x68; check I2C bus |
| ESP32 reboots when the motor runs | Brownout | Separate motor supply, common ground, add 100 uF near motor driver |
| Phone cannot see the device | Already connected elsewhere | Disconnect other phone; restart ESP32 |
| No sensor data but status works | No finger / low signal | Rest finger lightly on the sensor, wait |
| Values stop updating | Connection lost | Check Device log; reconnect |

## 8. Verification checklist

- [ ] Boot serial output names both sensors ready
- [ ] Device appears in scan as `ELDERCARE_ONE`
- [ ] Connection raises no UART-service error
- [ ] Status shows firmware 1.0.0 and protocol 1.1
- [ ] Red and green LED tests work
- [ ] Vibration test works
- [ ] Heart rate appears within ~20 s of a stable fingertip
- [ ] SpO2 appears within ~10 s and is plausible (90-100 typical)
- [ ] Motion view reacts to moving the board
- [ ] SOS button raises the emergency screen and stops on Acknowledge/Cancel
- [ ] A hard tap on a table raises a possible-fall event (may require tuning)
