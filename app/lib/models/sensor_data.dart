/// One sensor message received from the ESP32 over BLE.
///
/// A value is `null` when the firmware did not report it or when the reading
/// was rejected (for example a heart rate of 0 before a valid measurement).
/// The UI must display "--" rather than inventing a value.
class SensorData {
  const SensorData({
    this.heartRate,
    this.spo2,
    this.accelX,
    this.accelY,
    this.accelZ,
    this.gyroX,
    this.gyroY,
    this.gyroZ,
    this.accelMagnitude,
    this.motion = 'unknown',
    this.signalQuality,
    this.sensorValid = true,
    this.heartRateValid,
    this.spo2Valid,
    this.fallDetected = false,
    this.max30102,
    this.mpu6050,
    this.deviceTimestamp,
    required this.receivedAt,
    this.protocolVersion,
  });

  final int? heartRate;
  final double? spo2;
  final double? accelX;
  final double? accelY;
  final double? accelZ;
  final double? gyroX;
  final double? gyroY;
  final double? gyroZ;

  /// Total acceleration magnitude reported by the firmware, in g.
  final double? accelMagnitude;

  final String motion;
  final String? signalQuality;
  final bool sensorValid;

  /// Firmware flags telling whether the pulse/oxygen values are trustworthy.
  final bool? heartRateValid;
  final bool? spo2Valid;

  /// True when the firmware flagged a possible fall in this sensor cycle.
  final bool fallDetected;

  final bool? max30102;
  final bool? mpu6050;

  /// Timestamp sent by the ESP32. It may be missing or wrong if the device has
  /// no correct clock, so the app treats [receivedAt] as authoritative.
  final DateTime? deviceTimestamp;
  final DateTime receivedAt;
  final String? protocolVersion;

  bool get hasHeartRate => heartRate != null && heartRate! > 0;
  bool get hasSpo2 => spo2 != null && spo2! > 0;
  bool get hasMotion => accelX != null && accelY != null && accelZ != null;

  /// Magnitude in g, preferring the firmware value and falling back to the
  /// three axes when only those were reported.
  double? get magnitude {
    if (accelMagnitude != null) return accelMagnitude;
    if (!hasMotion) return null;
    final double x = accelX!;
    final double y = accelY!;
    final double z = accelZ!;
    return _sqrt(x * x + y * y + z * z);
  }

  String get motionLabel => motionLabelFor(motion);

  static double _sqrt(double v) {
    if (v <= 0) return 0;
    double guess = v;
    for (int i = 0; i < 24; i++) {
      guess = 0.5 * (guess + v / guess);
    }
    return guess;
  }

  static int? _toInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double? _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static bool _toBool(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final String v = value.toLowerCase();
      return v == 'true' || v == '1' || v == 'yes';
    }
    return fallback;
  }

  static bool? _toBoolOrNull(dynamic value) {
    if (value == null) return null;
    return _toBool(value);
  }

  factory SensorData.fromJson(Map<String, dynamic> json) {
    final bool? heartRateValid = _toBoolOrNull(json['heart_rate_valid']);
    final bool? spo2Valid = _toBoolOrNull(json['spo2_valid']);

    int? heartRate = _toInt(json['heart_rate']);
    if (heartRate != null && heartRate <= 0) heartRate = null;
    if (heartRateValid == false) heartRate = null;

    double? spo2 = _toDouble(json['spo2']);
    if (spo2 != null && (spo2 <= 0 || spo2 > 100)) spo2 = null;
    if (spo2Valid == false) spo2 = null;

    DateTime? deviceTimestamp;
    final dynamic ts = json['timestamp'];
    if (ts is num) {
      final int seconds = ts.toInt();
      if (seconds > 1000000000) {
        deviceTimestamp = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
      }
    }

    return SensorData(
      heartRate: heartRate,
      spo2: spo2,
      accelX: _toDouble(json['accel_x']),
      accelY: _toDouble(json['accel_y']),
      accelZ: _toDouble(json['accel_z']),
      gyroX: _toDouble(json['gyro_x']),
      gyroY: _toDouble(json['gyro_y']),
      gyroZ: _toDouble(json['gyro_z']),
      accelMagnitude: _toDouble(json['accel_magnitude']),
      motion: (json['motion'] ?? 'unknown').toString(),
      signalQuality: json['signal_quality']?.toString() ??
          json['quality']?.toString(),
      sensorValid: _toBool(json['valid'], fallback: true),
      heartRateValid: heartRateValid,
      spo2Valid: spo2Valid,
      fallDetected: _toBool(json['fall_detected']),
      max30102: _toBoolOrNull(json['max30102']),
      mpu6050: _toBoolOrNull(json['mpu6050']),
      deviceTimestamp: deviceTimestamp,
      receivedAt: DateTime.now(),
      protocolVersion: json['protocol_version']?.toString(),
    );
  }
}

/// Normalises the raw firmware motion string into a human label.
String motionLabelFor(String raw) {
  final String m = raw.toLowerCase();
  if (m.contains('fall')) return 'Possible fall';
  if (m.contains('device_movement') ||
      m.contains('shake') ||
      m.contains('movement')) {
    return 'Device movement detected';
  }
  if (m.contains('walk') || m.contains('active') || m.contains('moving')) {
    return 'Normal movement';
  }
  if (m.contains('stationary') || m.contains('idle') || m.contains('still')) {
    return 'Stationary';
  }
  if (m.contains('disconnect') ||
      m.contains('none') ||
      m.contains('offline') ||
      m.contains('unavailable')) {
    return 'Motion sensor disconnected';
  }
  return 'Unknown';
}
