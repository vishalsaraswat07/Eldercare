# Setup and first run

## 1. Toolchain

Install, in this order:

1. **Flutter 3.19+** (Dart 3.3+) from <https://docs.flutter.dev/get-started/install/windows>
2. **Android Studio** with the Android SDK (API 35) and at least one emulator or
   a physical phone with USB debugging enabled.
3. Accept the Android licences:

   ```powershell
   flutter doctor --android-licenses
   flutter doctor -v
   ```

`flutter doctor` should show a working Android toolchain. Fix anything it
flags before continuing.

## 2. Get the app dependencies

```powershell
cd C:\Users\Visha\ElderCareOne\app
flutter pub get
```

The pinned packages include `flutter_blue_plus` (BLE), `provider` (state),
`sqflite` (local history), `geolocator` (emergency location),
`flutter_local_notifications`, `url_launcher` (SMS, maps) and `fl_chart`.

`app/android/` includes `gradle/wrapper/gradle-wrapper.properties` but not the
`gradlew` scripts or `gradle-wrapper.jar`. If the build reports a missing
wrapper, copy `gradlew`, `gradlew.bat` and
`gradle/wrapper/gradle-wrapper.jar` from another Flutter project into
`app/android/`, or open `app/android` in Android Studio and let it create the
wrapper. Avoid running `flutter create .` inside `app/`; it can overwrite the
customised `AndroidManifest.xml`, Gradle files and `MainActivity.kt`.

## 3. Build and run

On a connected phone (recommended, the emulator has no BLE):

```powershell
flutter run
```

Release build:

```powershell
flutter build apk --release
```

The APK is written to `app\build\app\outputs\flutter-apk\app-release.apk`.
Release signing currently uses the debug key; create a real keystore and
configure `android/app/build.gradle` before distributing.

## 4. First run in the app

1. Read the disclaimer, optionally enter name, age and conditions, tick the
   acknowledgement and continue. You can skip the profile.
2. Open **Settings -> Profile** to add conditions, medications and current
   symptoms later.
3. Open **Caregivers** and add at least one contact. The first one can be made
   primary; SOS sends its number.
4. Open **Device**:
   - Grant Bluetooth and location permissions when asked. On Android 12+ BLE
     scan/connect permissions are requested; on Android 11 and older location is
     required for scanning.
   - Tap **Scan**, select `ELDERCARE_ONE`, wait for "Connected".
   - Use the test buttons to confirm red LED, green LED and vibration.
5. Confirm live values on **Home** and **Health**. Values show `--` until the
   first valid reading arrives.

## 5. Permissions explained

| Permission | Why |
| --- | --- |
| Bluetooth scan/connect | Find and talk to the device |
| Location (fine/coarse) | BLE scanning on Android 11 and older; emergency location on request |
| Notifications | Emergency and insight alerts |
| Vibration | Local alert feedback |

No SMS permission is requested: the app only opens the messaging composer with
a prefilled message. You press Send.

## 6. Battery and reliability notes

- Android may restrict background BLE. Disable battery optimisation for
  ElderCare One if the connection drops when the screen is off.
- Keep the app in recent tasks; a full swipe-away stops the process.
- Reconnection is automatic when enabled in Settings and a device was connected
  before.
- The ESP32 has no real-time clock. The app uses the phone time for storage and
  display; the firmware timestamp is informative only.

## 7. Troubleshooting

| Symptom | Check |
| --- | --- |
| No devices in scan | Device powered, advertising LED, Bluetooth on, permissions granted |
| Connects then drops | Distance, battery, phone BLE stack; toggle Bluetooth |
| "UART service" error | Correct firmware flashed; UUIDs unchanged |
| `--` readings | Finger on sensor, sensor warmed up, device connected |
| No notification | Notification permission, channel not silenced |
| SMS not prefilled | Caregiver has a valid phone number; default SMS app set |
| Build fails on Gradle | JDK 17 selected, `flutter doctor`, delete `app\.gradle` and retry |
