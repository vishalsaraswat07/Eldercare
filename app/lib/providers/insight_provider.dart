import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/health_insight.dart';
import '../models/sensor_data.dart';
import '../models/sensor_reading.dart';
import '../services/ai_health_service.dart';
import '../services/ble_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import 'alert_provider.dart';
import 'sensor_provider.dart';
import 'settings_provider.dart';

/// Drives the local, rule-based health insight.
class InsightProvider extends ChangeNotifier {
  InsightProvider({
    required this.ble,
    required this.sensor,
    required this.settings,
    required this.storage,
    required this.notifications,
    required this.alerts,
  }) {
    _subscriptions.add(ble.sensorStream.listen((_) => _schedule()));
    _subscriptions.add(ble.connectionStateStream.listen((_) => _schedule()));
    _settingsListener = _schedule;
    settings.addListener(_settingsListener);
    unawaited(generateNow());
  }

  final BleService ble;
  final SensorProvider sensor;
  final SettingsProvider settings;
  final StorageService storage;
  final NotificationService notifications;
  final AlertProvider alerts;

  final AiHealthService _ai = const AiHealthService();
  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];
  late final VoidCallback _settingsListener;

  Timer? _debounce;
  HealthInsight? _insight;
  List<SensorReading> _baseline = <SensorReading>[];
  DateTime? _baselineLoadedAt;
  DateTime? _lastGeneratedAt;
  DateTime? _lastPersistedAt;
  DateTime? _lastNotifiedAt;
  String? _lastNotifiedHeadline;
  bool _generating = false;
  bool _disposed = false;

  HealthInsight? get insight => _insight;
  DateTime? get lastGeneratedAt => _lastGeneratedAt;
  bool get isGenerating => _generating;

  void _schedule() {
    if (_disposed) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () {
      unawaited(generateNow());
    });
  }

  Future<void> _refreshBaseline(DateTime now) async {
    if (_baselineLoadedAt != null &&
        now.difference(_baselineLoadedAt!) < const Duration(seconds: 60)) {
      return;
    }
    try {
      _baseline = await storage.readingsBetween(
        from: now.subtract(const Duration(hours: 24)),
        to: now,
        limit: 4000,
      );
      _baselineLoadedAt = now;
    } catch (error) {
      debugPrint('Failed to load baseline: $error');
    }
  }

  Future<HealthInsight?> generateNow({bool allowNotification = true}) async {
    if (_disposed || _generating) return _insight;
    _generating = true;
    notifyListeners();

    try {
      final DateTime now = DateTime.now();
      await _refreshBaseline(now);

      final SensorData? live = sensor.latest;
      final List<SensorReading> merged = <SensorReading>[..._baseline];
      if (live != null) {
        merged.add(SensorReading.fromSensor(live));
      }

      final HealthInsight result = _ai.analyze(
        history: merged,
        latest: live == null ? null : SensorReading.fromSensor(live),
        age: settings.age,
        conditions: settings.conditions,
        symptoms: settings.currentSymptoms
            .split(RegExp(r'[,;]'))
            .map((String s) => s.trim())
            .where((String s) => s.isNotEmpty)
            .toList(),
        deviceConnected: ble.isConnected,
        emergencyActive: alerts.blocksInsights,
        now: now,
      );

      final HealthInsight? previous = _insight;
      _insight = result;
      _lastGeneratedAt = now;

      if (allowNotification && _shouldNotify(result, now)) {
        await notifications.showInsight(
          title: result.headline,
          body: _shorten(result.summary, 160),
        );
        _lastNotifiedAt = now;
        _lastNotifiedHeadline = result.headline;
      }

      if (_shouldPersist(previous, result, now)) {
        try {
          await storage.insertAiReport(result);
          _lastPersistedAt = now;
        } catch (error) {
          debugPrint('Failed to persist insight: $error');
        }
      }

      return result;
    } catch (error) {
      debugPrint('AI insight generation failed: $error');
      return _insight;
    } finally {
      _generating = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool _shouldPersist(
    HealthInsight? previous,
    HealthInsight result,
    DateTime now,
  ) {
    if (result.severity == InsightSeverity.insufficient) return false;
    if (previous == null) return true;
    if (previous.classification != result.classification) return true;
    if (previous.severity != result.severity) return true;
    if (_lastPersistedAt == null) return true;
    return now.difference(_lastPersistedAt!) >= const Duration(minutes: 10);
  }

  bool _shouldNotify(HealthInsight result, DateTime now) {
    if (!settings.notificationsEnabled) return false;
    if (result.severity != InsightSeverity.warning) return false;
    if (_lastNotifiedAt != null &&
        now.difference(_lastNotifiedAt!) < const Duration(minutes: 30)) {
      return false;
    }
    if (_lastNotifiedHeadline == result.headline &&
        _lastNotifiedAt != null &&
        now.difference(_lastNotifiedAt!) < const Duration(hours: 2)) {
      return false;
    }
    return true;
  }

  String _shorten(String text, int max) {
    if (text.length <= max) return text;
    return '${text.substring(0, max - 1)}…';
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    settings.removeListener(_settingsListener);
    for (final StreamSubscription<dynamic> sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }
}
