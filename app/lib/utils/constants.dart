import 'package:flutter/foundation.dart' show kIsWeb;

class AppConstants {
  AppConstants._();

  /// In the browser there is no way to reach the BLE device, so the web build
  /// runs on a realistic simulated feed. On Android this is false and the app
  /// talks to the real ESP32.
  static const bool demoMode = kIsWeb;

  static const String appName = 'ElderCare One';
  static const String tagline = 'Your safety. Their peace of mind.';
  static const String bleDeviceName = 'ELDERCARE_ONE';
  static const String protocolVersion = '1.1';
  static const int maxCaregivers = 5;
  static const Duration sensorStaleAfter = Duration(seconds: 12);
  static const Duration alertCooldown = Duration(seconds: 5);

  static const String medicalDisclaimer =
      'ElderCare One is an educational prototype. It is not a certified medical '
      'device and does not diagnose, predict or rule out any condition. Sensor '
      'readings can be inaccurate. Always seek professional medical advice for '
      'health concerns, and call local emergency services for severe symptoms.';
}
