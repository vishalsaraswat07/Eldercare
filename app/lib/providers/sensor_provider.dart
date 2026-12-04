import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/sensor_data.dart';
import '../models/sensor_reading.dart';
import '../services/ble_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

/// Holds the latest live reading and a short in-memory history for charts.
///
/// Readings are persisted to SQLite at most once every five seconds to avoid
/// flooding storage. Old values are kept only to show "last updated"; the UI
/// marks them stale instead of pretending they are live.
class SensorProvider extends ChangeNotifier {
  SensorProvider({required this.ble, required this.storage}) {
    _subscription = ble.sensorStream.listen(_onReading);
    unawaited(_loadHistory());
  }

  final BleService ble;
  final StorageService storage;

  StreamSubscription<SensorData>? _subscription;
  SensorData? _latest;
  List<SensorReading> _history = <SensorReading>[];
  DateTime? _lastPersistAt;
  bool _disposed = false;

  SensorData? get latest => _latest;
  List<SensorReading> get history => List<SensorReading>.unmodifiable(_history);
  DateTime? get lastReceivedAt => _latest?.receivedAt;

  bool get hasData => _latest != null;

  bool get isStale {
    final SensorData? data = _latest;
    if (data == null) return true;
    return DateTime.now().difference(data.receivedAt) >
        AppConstants.sensorStaleAfter;
  }

  int? get heartRate => _latest?.heartRate;
  double? get spo2 => _latest?.spo2;
  String get motionLabel => _latest?.motionLabel ?? 'Waiting for data';

  void _onReading(SensorData data) {
    _latest = data;
    _history.add(SensorReading.fromSensor(data));
    if (_history.length > 600) {
      _history.removeRange(0, _history.length - 600);
    }

    final DateTime now = DateTime.now();
    if (_lastPersistAt == null ||
        now.difference(_lastPersistAt!) >= const Duration(seconds: 5)) {
      _lastPersistAt = now;
      if (data.hasHeartRate || data.hasSpo2 || data.hasMotion) {
        unawaited(_persist(SensorReading.fromSensor(data)));
      }
    }
    if (!_disposed) notifyListeners();
  }

  /// Drops the in-memory chart history after the stored readings are cleared.
  void clearHistory() {
    _history = <SensorReading>[];
    if (!_disposed) notifyListeners();
  }

  Future<void> _persist(SensorReading reading) async {
    try {
      await storage.insertReading(reading);
    } catch (error) {
      debugPrint('Failed to persist reading: $error');
    }
  }

  Future<void> _loadHistory() async {
    try {
      final List<SensorReading> stored = await storage.recentReadings(limit: 120);
      if (_disposed) return;
      _history = <SensorReading>[...stored, ..._history];
      if (_history.length > 600) {
        _history.removeRange(0, _history.length - 600);
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load history: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
