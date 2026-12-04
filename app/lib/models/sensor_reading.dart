import 'sensor_data.dart';

/// A persisted sensor sample used for charts, history and the AI baseline.
class SensorReading {
  const SensorReading({
    this.id,
    required this.timestamp,
    this.heartRate,
    this.spo2,
    this.accelX,
    this.accelY,
    this.accelZ,
    this.gyroX,
    this.gyroY,
    this.gyroZ,
    this.motion = 'unknown',
    this.signalQuality,
  });

  final int? id;
  final DateTime timestamp;
  final int? heartRate;
  final double? spo2;
  final double? accelX;
  final double? accelY;
  final double? accelZ;
  final double? gyroX;
  final double? gyroY;
  final double? gyroZ;
  final String motion;
  final String? signalQuality;

  bool get hasHeartRate => heartRate != null && heartRate! > 0;
  bool get hasSpo2 => spo2 != null && spo2! > 0;
  String get motionLabel => motionLabelFor(motion);

  factory SensorReading.fromSensor(SensorData data) {
    return SensorReading(
      timestamp: data.receivedAt,
      heartRate: data.heartRate,
      spo2: data.spo2,
      accelX: data.accelX,
      accelY: data.accelY,
      accelZ: data.accelZ,
      gyroX: data.gyroX,
      gyroY: data.gyroY,
      gyroZ: data.gyroZ,
      motion: data.motion,
      signalQuality: data.signalQuality,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'heart_rate': heartRate,
      'spo2': spo2,
      'accel_x': accelX,
      'accel_y': accelY,
      'accel_z': accelZ,
      'gyro_x': gyroX,
      'gyro_y': gyroY,
      'gyro_z': gyroZ,
      'motion': motion,
      'signal_quality': signalQuality,
    };
  }

  factory SensorReading.fromMap(Map<String, Object?> map) {
    int? asInt(Object? v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return null;
    }

    double? asDouble(Object? v) {
      if (v is num) return v.toDouble();
      return null;
    }

    return SensorReading(
      id: asInt(map['id']),
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        asInt(map['timestamp']) ?? 0,
      ),
      heartRate: asInt(map['heart_rate']),
      spo2: asDouble(map['spo2']),
      accelX: asDouble(map['accel_x']),
      accelY: asDouble(map['accel_y']),
      accelZ: asDouble(map['accel_z']),
      gyroX: asDouble(map['gyro_x']),
      gyroY: asDouble(map['gyro_y']),
      gyroZ: asDouble(map['gyro_z']),
      motion: (map['motion'] ?? 'unknown').toString(),
      signalQuality: map['signal_quality']?.toString(),
    );
  }
}
