import 'dart:math';

import '../models/app_event.dart';
import '../models/caregiver.dart';
import '../models/sensor_reading.dart';
import 'storage_service.dart';

/// Fills local storage with believable sample data so the browser demo opens
/// with a populated history, caregivers and events instead of empty states.
///
/// This only runs in [AppConstants.demoMode] (the web build). The Android app
/// never calls it, so real users never see invented readings.
class DemoSeed {
  DemoSeed._();

  static Future<void> populate(StorageService storage) async {
    final Random random = Random(11);
    final DateTime now = DateTime.now();

    await storage.addCaregiver(
      const Caregiver(
        name: 'Sarah Whitfield',
        phone: '+15550142',
        relationship: 'Daughter',
        isPrimary: true,
        priority: 1,
      ),
    );
    await storage.addCaregiver(
      const Caregiver(
        name: 'Dr. Alan Reyes',
        phone: '+15550188',
        relationship: 'Family doctor',
        priority: 2,
      ),
    );

    double heartRate = 74;
    double spo2 = 97;
    const int samples = 90;
    for (int i = samples; i > 0; i--) {
      heartRate = (heartRate + (random.nextDouble() - 0.5) * 2.2).clamp(
        64.0,
        86.0,
      );
      spo2 = (spo2 + (random.nextDouble() - 0.5) * 0.5).clamp(95.0, 99.0);
      final bool moving = i % 9 == 0;
      await storage.insertReading(
        SensorReading(
          timestamp: now.subtract(Duration(minutes: i)),
          heartRate: heartRate.round(),
          spo2: spo2,
          accelX: moving ? (random.nextDouble() - 0.5) * 0.5 : 0.02,
          accelY: moving ? (random.nextDouble() - 0.5) * 0.5 : -0.01,
          accelZ: 1.0,
          motion: moving ? 'normal_movement' : 'stationary',
          signalQuality: 'good',
        ),
      );
    }

    final List<(AppEventType, String, String, Duration)> events =
        <(AppEventType, String, String, Duration)>[
      (
        AppEventType.deviceReconnected,
        'ble',
        'Reconnected to the Eldercare device.',
        const Duration(minutes: 4),
      ),
      (
        AppEventType.aiInsight,
        'app',
        'Insight generated: heart rate and oxygen within the usual range.',
        const Duration(minutes: 12),
      ),
      (
        AppEventType.deviceCommand,
        'app',
        'Sent "GET_STATUS" to the device.',
        const Duration(minutes: 26),
      ),
      (
        AppEventType.possibleFall,
        'ble',
        'The device reported a possible fall (impact with little movement '
            'afterwards). Not an SOS.',
        const Duration(hours: 5, minutes: 20),
      ),
      (
        AppEventType.sosApp,
        'app',
        'SOS triggered from the app.',
        const Duration(hours: 9),
      ),
      (
        AppEventType.alertAcknowledged,
        'app',
        'The SOS alert was acknowledged by the user.',
        const Duration(hours: 9, minutes: 1),
      ),
      (
        AppEventType.caregiverNotification,
        'app',
        'SMS composer opened for Sarah Whitfield.',
        const Duration(hours: 9, minutes: 1),
      ),
      (
        AppEventType.deviceDisconnected,
        'ble',
        'The Eldercare device disconnected.',
        const Duration(days: 1, hours: 3),
      ),
    ];

    for (final (AppEventType type, String source, String text, Duration ago)
        in events) {
      await storage.insertEvent(
        AppEvent(
          type: type,
          source: source,
          description: text,
          timestamp: now.subtract(ago),
          acknowledged: type == AppEventType.alertAcknowledged,
        ),
      );
    }
  }
}
