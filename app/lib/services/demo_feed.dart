import 'dart:async';
import 'dart:math';

import '../models/device_status.dart';
import '../models/sensor_data.dart';

/// Generates a believable stream of device messages for the browser build.
///
/// The browser cannot reach the ESP32 over Bluetooth, so the web demo drives
/// the exact same streams the real firmware would. Every value here is clearly
/// simulated: it follows the firmware payload shape but never claims to be a
/// real measurement.
class DemoFeed {
  DemoFeed({this.sensorPeriod = const Duration(milliseconds: 500)});

  final Duration sensorPeriod;

  final Random _random = Random(7);
  final StreamController<SensorData> _sensor =
      StreamController<SensorData>.broadcast();
  final StreamController<DeviceStatus> _status =
      StreamController<DeviceStatus>.broadcast();
  final StreamController<String> _log = StreamController<String>.broadcast();

  Stream<SensorData> get sensorStream => _sensor.stream;
  Stream<DeviceStatus> get statusStream => _status.stream;
  Stream<String> get logStream => _log.stream;

  Timer? _sensorTimer;
  Timer? _statusTimer;
  Timer? _beatTimer;
  final DateTime _startedAt = DateTime.now();

  double _heartRate = 72;
  double _spo2 = 97;
  int _alertCount = 0;
  bool _alertActive = false;
  String? _forcedMotion;
  int _tick = 0;

  void start() {
    if (_sensorTimer != null) return;
    _emitStatus();
    _emitSensor();
    _sensorTimer = Timer.periodic(sensorPeriod, (_) => _emitSensor());
    _statusTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _emitStatus(),
    );
    _log.add('Demo device ELDERCARE_ONE connected (simulated feed).');
  }

  void stop() {
    _sensorTimer?.cancel();
    _statusTimer?.cancel();
    _beatTimer?.cancel();
    _sensorTimer = null;
    _statusTimer = null;
    _beatTimer = null;
  }

  void pulseAlert() {
    _alertActive = true;
    _alertCount++;
    _emitStatus();
    _beatTimer?.cancel();
    _beatTimer = Timer(const Duration(seconds: 4), () {
      _alertActive = false;
      _emitStatus();
    });
  }

  void refreshStatus() => _emitStatus();

  void acknowledgeAlert() {
    _alertActive = false;
    _beatTimer?.cancel();
    _emitStatus();
  }

  void setMotion(String motion) {
    _forcedMotion = motion;
  }

  void _emitSensor() {
    _tick++;
    _sensor.add(
      SensorData(
        heartRate: null,
        spo2: null,
        accelX: 0.0,
        accelY: 0.0,
        accelZ: 1.0,
        accelMagnitude: 1.0,
        gyroX: 0.0,
        gyroY: 0.0,
        gyroZ: 0.0,
        motion: 'stationary',
        signalQuality: 'none',
        sensorValid: false,
        heartRateValid: false,
        spo2Valid: false,
        fallDetected: false,
        max30102: false,
        mpu6050: false,
        receivedAt: DateTime.now(),
        protocolVersion: '1.1',
      ),
    );
  }

  void _emitStatus() {
    _status.add(
      DeviceStatus(
        device: 'ELDERCARE_ONE',
        connection: 'disconnected',
        max30102: false,
        mpu6050: false,
        firmwareVersion: '1.0.0',
        protocolVersion: '1.1',
        receivedAt: DateTime.now(),
        bleConnected: false,
        uptimeMs: DateTime.now().difference(_startedAt).inMilliseconds,
        alertActive: false,
        alertCount: 0,
        fallThresholdG: 2.4,
        fallJerkG: 3.1,
        buttonPressed: false,
      ),
    );
  }

  void dispose() {
    stop();
    _sensor.close();
    _status.close();
    _log.close();
  }
}
