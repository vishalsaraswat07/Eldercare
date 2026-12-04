import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_event.dart';
import '../models/device_status.dart';
import '../services/ble_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../utils/ble_protocol.dart';
import '../utils/constants.dart';
import 'settings_provider.dart';

/// Connection state, discovery results, device diagnostics and commands.
class DeviceProvider extends ChangeNotifier {
  DeviceProvider({
    required this.ble,
    required this.storage,
    required this.notifications,
    required this.settings,
  }) {
    ble.autoReconnect = settings.autoReconnect;
    settings.addListener(_onSettingsChanged);
    _connState = ble.connectionState;
    _status = ble.lastStatus;
    _subscriptions.add(ble.connectionStateStream.listen(_onConnectionState));
    _subscriptions.add(ble.statusStream.listen(_onStatus));
    _subscriptions.add(ble.scanResultsStream.listen(_onScanResults));
    _subscriptions.add(ble.logStream.listen(_onLog));
  }

  final BleService ble;
  final StorageService storage;
  final NotificationService notifications;
  final SettingsProvider settings;

  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];
  final List<String> _logs = <String>[];

  BleConnectionState _connState = BleConnectionState.disconnected;
  DeviceStatus? _status;
  List<DiscoveredDevice> _scanResults = <DiscoveredDevice>[];
  bool _scanning = false;
  String? _lastError;
  bool _wasConnected = false;

  BleConnectionState get connectionState => _connState;
  DeviceStatus? get status => _status;
  List<DiscoveredDevice> get scanResults => _scanResults;
  bool get isScanning => _scanning;
  bool get isConnected => _connState == BleConnectionState.connected;
  bool get isConnecting => _connState == BleConnectionState.connecting;
  String? get lastError => _lastError;
  List<String> get logs => List<String>.unmodifiable(_logs);
  String? get deviceName => ble.deviceName;
  bool get hasPreviousDevice => ble.hasPreviousDevice;

  /// False only where no device connection is possible at all. The browser
  /// demo still offers the connect actions because it drives a simulated feed.
  bool get isBleSupported => ble.isSupported || AppConstants.demoMode;

  String get connectionLabel {
    switch (_connState) {
      case BleConnectionState.connected:
        return 'Connected';
      case BleConnectionState.connecting:
        return 'Connecting…';
      case BleConnectionState.scanning:
        return 'Scanning…';
      case BleConnectionState.disconnected:
        return 'Not connected';
    }
  }

  bool get sensorsOk => _status?.sensorsOk ?? false;

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }

  void _onSettingsChanged() {
    ble.autoReconnect = settings.autoReconnect;
  }

  void _onConnectionState(BleConnectionState next) {
    final BleConnectionState previous = _connState;
    _connState = next;
    _scanning = ble.isScanning;

    if (next == BleConnectionState.connected) {
      if (_wasConnected) {
        unawaited(_record(
          AppEvent(
            type: AppEventType.deviceReconnected,
            source: 'ble',
            description: 'Reconnected to the Eldercare device.',
            timestamp: DateTime.now(),
          ),
        ));
        unawaited(notifications.showDevice(
          title: 'Eldercare device reconnected',
          body: 'Live readings are available again.',
        ));
      }
      _wasConnected = true;
    } else if (next == BleConnectionState.disconnected &&
        previous == BleConnectionState.connected) {
      unawaited(_record(
        AppEvent(
          type: AppEventType.deviceDisconnected,
          source: 'ble',
          description: 'The Eldercare device disconnected.',
          timestamp: DateTime.now(),
        ),
      ));
      unawaited(notifications.showDevice(
        title: 'Eldercare device disconnected',
        body: 'Readings have stopped. Reconnect from the Home tab.',
      ));
    }
    notifyListeners();
  }

  Future<void> _record(AppEvent event) async {
    try {
      await storage.insertEvent(event);
    } catch (error) {
      debugPrint('Failed to store event: $error');
    }
  }

  void _onStatus(DeviceStatus status) {
    _status = status;
    notifyListeners();
  }

  void _onScanResults(List<DiscoveredDevice> results) {
    _scanResults = results;
    _scanning = ble.isScanning;
    notifyListeners();
  }

  void _onLog(String message) {
    _logs.add(message);
    if (_logs.length > 40) _logs.removeAt(0);
    notifyListeners();
  }

  Future<void> startScan() async {
    _lastError = null;
    if (!ble.isSupported) {
      await connectDemo();
      return;
    }
    try {
      await ble.startScan();
    } catch (error) {
      _lastError = ble.humanize(error);
      notifyListeners();
      rethrow;
    } finally {
      _scanning = ble.isScanning;
      notifyListeners();
    }
  }

  /// Connects the simulated browser feed so the whole app shows a live,
  /// fully-connected device even though Web Bluetooth is unavailable.
  Future<void> connectDemo() async {
    _lastError = null;
    _connState = BleConnectionState.connecting;
    notifyListeners();
    await ble.connectDemo();
    _connState = ble.connectionState;
    notifyListeners();
  }

  Future<void> stopScan() async {
    await ble.stopScan();
    _scanning = false;
    notifyListeners();
  }

  Future<void> connect(DiscoveredDevice device) async {
    _lastError = null;
    _connState = BleConnectionState.connecting;
    notifyListeners();
    try {
      await ble.connect(device.device);
    } catch (error) {
      _lastError = ble.humanize(error);
      _connState = ble.connectionState;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> reconnect() async {
    _lastError = null;
    try {
      await ble.reconnect();
    } catch (error) {
      _lastError = ble.humanize(error);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> disconnect() async {
    await ble.disconnect();
    notifyListeners();
  }

  Future<void> sendCommand(String command) async {
    try {
      await ble.sendCommand(command);
      unawaited(_record(
        AppEvent(
          type: AppEventType.deviceCommand,
          source: 'app',
          description: 'Sent "$command" to the device.',
          timestamp: DateTime.now(),
        ),
      ));
    } catch (error) {
      _lastError = ble.humanize(error);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> testRedLed() => sendCommand(BleCommands.testLedRed);

  Future<void> testGreenLed() => sendCommand(BleCommands.testLedGreen);

  Future<void> testVibration() => sendCommand(BleCommands.testVibration);

  Future<void> refreshStatus() => sendCommand(BleCommands.getStatus);

  @override
  void dispose() {
    settings.removeListener(_onSettingsChanged);
    for (final StreamSubscription<dynamic> sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }
}
