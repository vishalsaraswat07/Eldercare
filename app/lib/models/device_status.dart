/// Status message sent by the ESP32 in response to GET_STATUS and periodically.
class DeviceStatus {
  const DeviceStatus({
    required this.device,
    required this.connection,
    required this.max30102,
    required this.mpu6050,
    this.firmwareVersion,
    this.protocolVersion,
    this.receivedAt,
    this.protocol,
    this.bleConnected,
    this.uptimeMs,
    this.alertActive = false,
    this.alertCount,
    this.fallThresholdG,
    this.fallJerkG,
    this.buttonPressed,
  });

  final String device;
  final String connection;
  final bool max30102;
  final bool mpu6050;
  final String? firmwareVersion;
  final String? protocolVersion;
  final DateTime? receivedAt;

  /// Optional per-subsystem protocol info from the firmware.
  final Map<String, dynamic>? protocol;

  /// Link state as reported by the firmware itself.
  final bool? bleConnected;

  /// Milliseconds since the device booted.
  final int? uptimeMs;

  /// True while a local alarm (SOS or possible fall) is active on the device.
  final bool alertActive;

  /// Number of alerts raised since the device booted.
  final int? alertCount;

  /// Configured fall-detection thresholds, in g.
  final double? fallThresholdG;
  final double? fallJerkG;

  /// True when the physical SOS button is currently held down.
  final bool? buttonPressed;

  bool get sensorsOk => max30102 && mpu6050;

  /// Human-readable uptime such as "1h 04m" or "3m 12s".
  String? get uptimeLabel {
    final int? ms = uptimeMs;
    if (ms == null || ms < 0) return null;
    final int totalSeconds = ms ~/ 1000;
    final int hours = totalSeconds ~/ 3600;
    final int minutes = (totalSeconds % 3600) ~/ 60;
    final int seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    if (minutes > 0) {
      return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
    }
    return '${seconds}s';
  }

  static bool _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final String v = value.toLowerCase();
      return v == 'true' || v == '1';
    }
    return false;
  }

  static bool? _toBoolOrNull(dynamic value) {
    if (value == null) return null;
    return _toBool(value);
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

  factory DeviceStatus.fromJson(Map<String, dynamic> json) {
    final dynamic rawProtocol = json['protocol'];
    return DeviceStatus(
      device: (json['device'] ?? 'ELDERCARE_ONE').toString(),
      connection: (json['connection'] ?? 'connected').toString(),
      max30102: _toBool(json['max30102']),
      mpu6050: _toBool(json['mpu6050']),
      firmwareVersion: json['firmware_version']?.toString(),
      protocolVersion: json['protocol_version']?.toString(),
      receivedAt: DateTime.now(),
      protocol: rawProtocol is Map<String, dynamic> ? rawProtocol : null,
      bleConnected: _toBoolOrNull(json['ble_connected']),
      uptimeMs: _toInt(json['uptime_ms']),
      alertActive: _toBool(json['alert_active']),
      alertCount: _toInt(json['alert_count']),
      fallThresholdG: _toDouble(json['fall_threshold_g']),
      fallJerkG: _toDouble(json['fall_jerk_g']),
      buttonPressed: _toBoolOrNull(json['button']),
    );
  }
}
