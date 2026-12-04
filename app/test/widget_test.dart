import 'package:flutter_test/flutter_test.dart';

import 'package:eldercare_one/models/device_status.dart';
import 'package:eldercare_one/models/sensor_data.dart';

void main() {
  group('SensorData.fromJson', () {
    test('parses every field the firmware sends', () {
      final SensorData data = SensorData.fromJson(<String, dynamic>{
        'type': 'sensor',
        'protocol_version': '1.1',
        'timestamp': 1700000000,
        'heart_rate': 72,
        'spo2': 97.5,
        'heart_rate_valid': true,
        'spo2_valid': true,
        'accel_x': 0.1,
        'accel_y': -0.2,
        'accel_z': 0.98,
        'gyro_x': 1.5,
        'gyro_y': -2.5,
        'gyro_z': 0.0,
        'accel_magnitude': 1.01,
        'motion': 'stationary',
        'fall_detected': false,
        'max30102': true,
        'mpu6050': true,
        'valid': true,
      });

      expect(data.heartRate, 72);
      expect(data.spo2, 97.5);
      expect(data.heartRateValid, isTrue);
      expect(data.spo2Valid, isTrue);
      expect(data.accelMagnitude, 1.01);
      expect(data.fallDetected, isFalse);
      expect(data.max30102, isTrue);
      expect(data.mpu6050, isTrue);
      expect(data.hasMotion, isTrue);
      expect(data.motionLabel, 'Stationary');
      expect(data.deviceTimestamp, isNotNull);
    });

    test('drops invalid readings instead of showing a fake value', () {
      final SensorData data = SensorData.fromJson(<String, dynamic>{
        'type': 'sensor',
        'heart_rate': 0,
        'spo2': 0.0,
        'heart_rate_valid': false,
        'spo2_valid': false,
        'accel_x': 0.0,
        'accel_y': 0.0,
        'accel_z': 0.0,
        'motion': 'unknown',
      });

      expect(data.heartRate, isNull);
      expect(data.spo2, isNull);
      expect(data.hasHeartRate, isFalse);
      expect(data.hasSpo2, isFalse);
    });

    test('falls back to axis math when magnitude is absent', () {
      final SensorData data = SensorData.fromJson(<String, dynamic>{
        'accel_x': 3.0,
        'accel_y': 4.0,
        'accel_z': 0.0,
      });

      expect(data.accelMagnitude, isNull);
      expect(data.magnitude, closeTo(5.0, 0.0001));
    });

    test('flags a possible fall', () {
      final SensorData data = SensorData.fromJson(<String, dynamic>{
        'motion': 'fall',
        'fall_detected': true,
      });

      expect(data.fallDetected, isTrue);
      expect(data.motionLabel, 'Possible fall');
    });
  });

  group('DeviceStatus.fromJson', () {
    test('parses diagnostics the firmware reports', () {
      final DeviceStatus status = DeviceStatus.fromJson(<String, dynamic>{
        'type': 'status',
        'protocol_version': '1.1',
        'device': 'ELDERCARE_ONE',
        'connection': 'connected',
        'firmware_version': '1.0.0',
        'max30102': true,
        'mpu6050': true,
        'ble_connected': true,
        'uptime_ms': 3900000,
        'alert_active': false,
        'alert_count': 3,
        'fall_threshold_g': 2.2,
        'fall_jerk_g': 3.5,
        'button': false,
      });

      expect(status.firmwareVersion, '1.0.0');
      expect(status.sensorsOk, isTrue);
      expect(status.bleConnected, isTrue);
      expect(status.uptimeMs, 3900000);
      expect(status.uptimeLabel, '1h 05m');
      expect(status.alertActive, isFalse);
      expect(status.alertCount, 3);
      expect(status.fallThresholdG, 2.2);
      expect(status.fallJerkG, 3.5);
      expect(status.buttonPressed, isFalse);
    });

    test('reports unknown fields as null rather than guessing', () {
      final DeviceStatus status = DeviceStatus.fromJson(<String, dynamic>{
        'type': 'status',
        'device': 'ELDERCARE_ONE',
      });

      expect(status.uptimeLabel, isNull);
      expect(status.alertCount, isNull);
      expect(status.buttonPressed, isNull);
      expect(status.fallThresholdG, isNull);
      expect(status.alertActive, isFalse);
    });
  });
}
