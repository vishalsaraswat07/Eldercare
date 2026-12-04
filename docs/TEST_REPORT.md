# Test report

Date: 2026-12-01
Scope: ElderCare One Flutter app (`app/`) and ESP32 firmware
(`firmware/eldercare_one/`).

## Verdict

**Not built, not flashed, not run.** This machine has no Flutter, Dart, Java,
Android SDK, Arduino toolchain or BLE hardware. The source is complete and was
reviewed statically, but every result below is a code review finding, not a
measured one. No APK is included.

Do not treat any safety behaviour as verified until the manual plan in section 5
has been executed on a real phone and device.

## 1. What was possible here

- Full source authoring for models, services, providers, screens, widgets,
  Android configuration, firmware and documentation.
- Static cross-checks that screens only call provider/service members that
  exist in this repository (names, parameters, return types), and that every
  screen imported by the shell exists.
- Static fixes for defects found during that review (section 3).
- Consistency checks of the BLE JSON field names between the app models and the
  firmware output.
- Review of permission declarations, protocol framing, and data-deletion flows.

## 2. Static verification performed

| Area | Method | Result |
| --- | --- | --- |
| Screen imports | Confirmed every imported screen file exists | Pass after adding `history_screen.dart` and `insights_screen.dart` |
| Provider APIs | Grepped declarations and matched calls from screens | Consistent for device, sensor, alert, caregiver, history, insight, settings |
| Service APIs | Matched storage/notification/BLE calls to declarations | Consistent |
| BLE field names | Compared `sensor_data.dart`, `device_status.dart`, `alert_event.dart` with firmware JSON | Aligned (`heart_rate`, `spo2`, `accel_x`, `event`, etc.) |
| UUIDs | Compared `BleUuids` with firmware constants | Identical |
| Command strings | Compared `BleCommands` with firmware parser | Identical |
| Permission list | Reviewed manifest against features used | BLE, location, notifications, internet, vibrate declared; no SMS permission |
| Disclaimer presence | Checked health, insight, emergency, settings, onboarding | Present |

## 3. Defects found and fixed during static review

1. `history_screen.dart` and `insights_screen.dart` were imported by four
   screens but missing; both were written, with `HistoryScreen` accepting the
   optional `initialFilter` used by Home/Health/Movement.
2. `device_screen.dart` hid the "no devices found" message while scanning
   (inner empty check was unreachable); the section now renders while scanning
   or when results exist.
3. Onboarding's age validator rejected an empty optional age; it now accepts
   blank input.
4. Movement screen dereferenced a nullable sensor object without promotion; the
   guard now promotes safely.
5. `main.dart` used `SingleChildWidget` without the required import/type
   mismatch; the provider list is now untyped and inferred.
6. Removed a duplicate BLE advertising preference call and added missing
   firmware forward declarations so the BLE write callback compiles.
7. Firmware suppressed the first fall/SOS in the first cooldown window after
   boot; cooldowns now apply only after the first alert.

## 4. Unverified external APIs (highest risk)

These are version-sensitive and must be confirmed by a real build:

- `flutter_blue_plus` 1.32: `BluetoothDevice.connect(timeout:)`,
  `connectionState`, `discoverServices`, `characteristic.onValueReceived`,
  `setNotifyValue`, `advertisementData.advName`, `ScanResult.rssi`.
- `flutter_local_notifications` 17:
  `AndroidFlutterLocalNotificationsPlugin.requestNotificationsPermission`,
  `createNotificationChannel`, full-screen intent.
- `geolocator` 12: `getCurrentPosition(locationSettings:)`,
  `getLastKnownPosition`.
- `fl_chart` 0.68: `SideTitles`, `TitleMeta`, `LineTouchTooltipData.tooltipBgColor`.
- `url_launcher`: `launchUrl` with `externalApplication` for `sms:` and `geo:`.
- `provider` 6: `ChangeNotifierProvider.value` re-creation warnings.
- Android Gradle plugin 8.6.0 with compileSdk 35; Kotlin 1.9.24; Gradle 8.7.
  Toolchain compatibility not proven; adjust to the versions `flutter create`
  generates if the build complains.
- Android 12+ runtime permission sequence for scan/connect versus Android 11
  location requirement; the pre-12 fallback path is coded but not exercised.
- Launcher icon is a vector in `mipmap/ic_launcher.xml`; accepted by modern
  AAPT but not seen rendered.
- Firmware: Arduino-ESP32 core version, `BLEDevice` API compatibility,
  SparkFun MAX3010x library on a MAX30102, `spo2_algorithm` linkage,
  ArduinoJson 7 handling of `StaticJsonDocument`.
- Firmware sends command replies directly inside the BLE write callback with a
  few milliseconds of delay between chunks. If the stack proves unstable under
  rapid commands, move replies to a queue drained from `loop()`.
- Vibration motor driver choice and flyback protection are requirements, not
  validated hardware.

## 5. Manual test plan (required before any use)

Test on a physical Android phone with BLE and a fully wired device.

| ID | Test | Steps | Expected |
| --- | --- | --- | --- |
| T01 | Fresh install | Install, open | Disclaimer shown; onboarding accepts or skips; no crash |
| T02 | Profile save | Enter name/age/conditions, save, reopen | Values persist; age blank accepted |
| T03 | Permission flow | Device -> Scan on Android 12+ | Bluetooth permissions requested; nothing crashes on deny |
| T04 | Scan/connect | Scan, tap `ELDERCARE_ONE` | Connects; green LED on; diagnostics show 1.0.0 / 1.1, both sensors |
| T05 | Live readings | Finger on MAX30102, wait | HR appears and updates; SpO2 plausible; values persist across tabs |
| T06 | Stale handling | Move out of range, wait 12 s | Values stop updating; stale label; no invented numbers |
| T07 | Motion | Move/tilt board | Motion label changes; accel/gyro bars respond |
| T08 | LED/vibration tests | Tap each test button | Each acts once, acks in log; red/green/ motor behave |
| T09 | Hardware SOS | Press button | Emergency overlay; event stored; red blink + motor; SMS composer opens to primary if enabled |
| T10 | Acknowledge | In alert, tap Acknowledge | Alert resolves; motor/LED stop; event recorded |
| T11 | Cancel | Repeat, Cancel with confirmation | Same, state shows cancelled |
| T12 | Possible fall | Drop board from ~20 cm onto a cushion (repeat) | Possible-fall event; informational notification; **no** emergency overlay |
| T13 | Caregivers | Add two, set primary, edit, delete | Max 5 enforced; primary moves correctly; validations block bad phone |
| T14 | History | After T09-T12 open History | Events listed newest first, date groups, filters work, fall filter from Movement works |
| T15 | Insights | Open Health -> Full insight | Local reasoning shown; disclaimer; refresh works; no data yields "not enough" language |
| T16 | Fall sensitivity | Change slider, reconnect/reboot ESP32 | New thresholds reported in status and persisted after power cycle |
| T17 | Auto reconnect | Walk away, return | Reconnects when enabled; event recorded; disabled keeps disconnected |
| T18 | Clear sensor history | Settings -> Clear sensor history | Charts and recent readings reset; profile and caregivers remain |
| T19 | Delete all data | Settings -> Delete all stored data | Events, readings, caregivers cleared; profile/preferences remain; app usable |
| T20 | Offline use | No device | UI shows placeholders; no crash; history and settings usable |
| T21 | Long session | 30+ min connected | No leak/crash; notifications still arrive; reconnect still works |
| T22 | Background | Lock screen, trigger SOS | Notification appears; opening returns to emergency state |

## 6. Acceptance criteria

- T01-T12 pass with zero crashes on at least one Android 11 device and one
  Android 13+ device.
- No case may show a fabricated heart rate, SpO2 or location. Invalid data must
  be `--` or an explicit "not measured" message.
- The emergency overlay must never be dismissible without acknowledge/cancel.
- An SMS must never be reported as "sent"; wording must say the app was opened.
- Fall sensitivity must persist across an ESP32 power cycle.

## 7. Known product limitations (accepted, documented)

- Fall detection is heuristic and can miss real falls or fire on hard impacts.
- SpO2 is an estimate from a hobby sensor; not clinical.
- BLE drops are possible under Android battery management; the app cannot
  guarantee background monitoring.
- Emergency notifications use `fullScreenIntent` with the
  `USE_FULL_SCREEN_INTENT` permission, but Android 14+ may restrict full-screen
  intents for apps that are not alarms or calling apps. The heads-up
  notification should still appear; the in-app overlay requires the app to be
  running.
- No cloud, no remote monitoring, no account, no SMS delivery confirmation.
- Only one phone can connect at a time; firmware updates need USB.
- All data is on the phone; uninstalling the app deletes it.

## 8. Recommendation

Before claiming the project works, run section 5 on hardware. Start with T04-T09
because they cover the connection and the safety-critical path. If a build fails,
resolve toolchain versions first (`flutter doctor`, Gradle/AGP/Kotlin, JDK 17),
then repeat T04-T09. Do not distribute a release APK signed with the debug key.
