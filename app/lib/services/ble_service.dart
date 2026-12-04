import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/alert_event.dart';
import '../models/device_status.dart';
import '../models/sensor_data.dart';
import '../utils/ble_protocol.dart';
import '../utils/constants.dart';
import 'demo_feed.dart';

enum BleConnectionState { disconnected, connecting, connected, scanning }

class BleException implements Exception {
  BleException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A scan result exposed to the UI without leaking flutter_blue_plus types.
class DiscoveredDevice {
  const DiscoveredDevice({
    required this.id,
    required this.name,
    required this.rssi,
    required this.device,
  });

  final String id;
  final String name;
  final int rssi;
  final BluetoothDevice device;
}

/// Owns the BLE central role: scanning, connecting, subscribing to TX
/// notifications and writing commands to RX.
///
/// UI and providers consume plain Dart streams; all flutter_blue_plus usage is
/// contained here.
class BleService extends ChangeNotifier {
  BleService._internal();

  static final BleService _instance = BleService._internal();

  factory BleService() => _instance;

  final StreamController<SensorData> _sensorController =
      StreamController<SensorData>.broadcast();
  final StreamController<DeviceStatus> _statusController =
      StreamController<DeviceStatus>.broadcast();
  final StreamController<AlertEvent> _alertController =
      StreamController<AlertEvent>.broadcast();
  final StreamController<Map<String, dynamic>> _ackController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<List<DiscoveredDevice>> _scanController =
      StreamController<List<DiscoveredDevice>>.broadcast();
  final StreamController<String> _logController =
      StreamController<String>.broadcast();
  final StreamController<BleConnectionState> _connectionController =
      StreamController<BleConnectionState>.broadcast();

  Stream<SensorData> get sensorStream => _sensorController.stream;
  Stream<DeviceStatus> get statusStream => _statusController.stream;
  Stream<AlertEvent> get alertStream => _alertController.stream;
  Stream<Map<String, dynamic>> get ackStream => _ackController.stream;
  Stream<List<DiscoveredDevice>> get scanResultsStream =>
      _scanController.stream;
  Stream<String> get logStream => _logController.stream;
  Stream<BleConnectionState> get connectionStateStream =>
      _connectionController.stream;

  final NdjsonAssembler _assembler = NdjsonAssembler();

  BluetoothDevice? _device;
  BluetoothCharacteristic? _rxCharacteristic;

  StreamSubscription<List<int>>? _txSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  StreamSubscription<List<ScanResult>>? _scanSub;
  Timer? _scanTimer;
  Timer? _reconnectTimer;

  BleConnectionState _connectionState = BleConnectionState.disconnected;
  DeviceStatus? _lastStatus;
  SensorData? _lastSensor;
  DateTime? _lastCommunicationAt;
  bool _isScanning = false;
  bool _userDisconnect = false;
  int _reconnectAttempts = 0;

  final List<DiscoveredDevice> _scanResults = <DiscoveredDevice>[];
  final Map<String, DateTime> _alertCooldowns = <String, DateTime>{};
  final List<String> _seenAlertKeys = <String>[];

  bool autoReconnect = true;

  /// Browser builds have no BLE, so they run on a simulated feed that drives
  /// the same streams. It is started once the demo connects.
  final DemoFeed _demo = DemoFeed();
  bool _demoConnected = false;

  BleConnectionState get connectionState => _connectionState;
  DeviceStatus? get lastStatus => _lastStatus;
  SensorData? get lastSensor => _lastSensor;
  DateTime? get lastCommunicationAt => _lastCommunicationAt;
  bool get isScanning => _isScanning;
  bool get isConnected => _connectionState == BleConnectionState.connected;
  List<DiscoveredDevice> get scanResults =>
      List<DiscoveredDevice>.unmodifiable(_scanResults);

  /// Web builds cannot scan for or talk to the BLE device.
  bool get isSupported => !kIsWeb;

  /// True when running on the simulated browser feed.
  bool get isDemo => _demoConnected;

  String? get deviceName {
    if (_demoConnected) return AppConstants.bleDeviceName;
    final String name = _device?.platformName ?? '';
    if (name.isNotEmpty) return name;
    return _lastStatus?.device;
  }

  bool get hasPreviousDevice => _demoConnected || _device != null;

  /// Starts the simulated browser feed and reports the device as connected.
  /// Only used when [isSupported] is false.
  Future<void> connectDemo() async {
    if (_demoConnected) return;
    _demoConnected = true;
    _assembler.reset();
    _setState(BleConnectionState.connecting);
    _demo.sensorStream.listen(_onDemoSensor);
    _demo.statusStream.listen(_onDemoStatus);
    _demo.logStream.listen(_logController.add);
    _demo.start();
    _lastCommunicationAt = DateTime.now();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _setState(BleConnectionState.connected);
  }

  void _onDemoSensor(SensorData data) {
    _lastSensor = data;
    _lastCommunicationAt = DateTime.now();
    _sensorController.add(data);
  }

  void _onDemoStatus(DeviceStatus status) {
    _lastStatus = status;
    _statusController.add(status);
  }

  void _setState(BleConnectionState next) {
    if (_connectionState == next) return;
    _connectionState = next;
    _connectionController.add(next);
    notifyListeners();
  }

  /// Requests the two runtime permissions required on Android 12+.
  Future<void> ensureBlePermissions() async {
    if (kIsWeb) {
      throw BleException(
        'Direct Bluetooth is not available in a web browser. The app works '
        'fully on Android; open the APK there to connect to the device.',
      );
    }
    final PermissionStatus scan = await Permission.bluetoothScan.request();
    final PermissionStatus connect = await Permission.bluetoothConnect.request();
    if (!scan.isGranted || !connect.isGranted) {
      throw BleException(
        'Bluetooth permission is required. Allow "Nearby devices" for '
        'ElderCare One in Android settings, then try again.',
      );
    }
  }

  Future<void> startScan({Duration timeout = const Duration(seconds: 12)}) async {
    if (_isScanning) return;
    await ensureBlePermissions();

    final BluetoothAdapterState adapter =
        await FlutterBluePlus.adapterState.first;
    if (adapter != BluetoothAdapterState.on) {
      throw BleException('Bluetooth is turned off. Turn on Bluetooth and try again.');
    }

    _scanResults.clear();
    _scanController.add(const <DiscoveredDevice>[]);

    await _scanSub?.cancel();
    _scanSub = FlutterBluePlus.onScanResults.listen(_handleScanResults);

    try {
      await FlutterBluePlus.startScan(timeout: timeout);
    } on PlatformException {
      // Android < 12 requires location permission to discover BLE devices.
      final PermissionStatus location =
          await Permission.locationWhenInUse.request();
      if (!location.isGranted) {
        throw BleException(
          'Location permission is needed to scan for Bluetooth devices on this '
          'Android version.',
        );
      }
      await FlutterBluePlus.startScan(timeout: timeout);
    }

    _isScanning = true;
    notifyListeners();

    _scanTimer?.cancel();
    _scanTimer = Timer(timeout, () {
      unawaited(stopScan());
    });
  }

  void _handleScanResults(List<ScanResult> results) {
    final Map<String, DiscoveredDevice> map = <String, DiscoveredDevice>{};
    for (final ScanResult r in results) {
      final String advName = r.advertisementData.advName;
      final String name = advName.isNotEmpty ? advName : r.device.platformName;
      final bool nameMatches = name.toUpperCase().contains('ELDERCARE');
      final bool serviceMatches = r.advertisementData.serviceUuids.any(
        (Guid g) => g.toString().toLowerCase() == BleUuids.service,
      );
      if (!nameMatches && !serviceMatches) continue;

      map[r.device.remoteId.str] = DiscoveredDevice(
        id: r.device.remoteId.str,
        name: name.isEmpty ? 'Unknown device' : name,
        rssi: r.rssi,
        device: r.device,
      );
    }
    final List<DiscoveredDevice> list = map.values.toList()
      ..sort((DiscoveredDevice a, DiscoveredDevice b) => b.rssi.compareTo(a.rssi));
    _scanResults
      ..clear()
      ..addAll(list);
    _scanController.add(List<DiscoveredDevice>.unmodifiable(list));
    notifyListeners();
  }

  Future<void> stopScan() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {
      // Ignore adapter-level failures when stopping.
    }
    await _scanSub?.cancel();
    _scanSub = null;
    if (_isScanning) {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> connect(BluetoothDevice device) async {
    await stopScan();
    _userDisconnect = false;
    _reconnectTimer?.cancel();
    _device = device;
    _assembler.reset();
    _setState(BleConnectionState.connecting);

    try {
      await device.connect(timeout: const Duration(seconds: 20));

      await _connectionSub?.cancel();
      _connectionSub = device.connectionState.listen(
        (BluetoothConnectionState state) {
          if (state == BluetoothConnectionState.disconnected &&
              !_userDisconnect) {
            _onUnexpectedDisconnect();
          }
        },
      );

      final List<BluetoothService> services = await device.discoverServices();
      BluetoothCharacteristic? tx;
      BluetoothCharacteristic? rx;

      for (final BluetoothService service in services) {
        if (service.uuid.toString().toLowerCase() != BleUuids.service) continue;
        for (final BluetoothCharacteristic characteristic
            in service.characteristics) {
          final String uuid = characteristic.uuid.toString().toLowerCase();
          if (uuid == BleUuids.tx) tx = characteristic;
          if (uuid == BleUuids.rx) rx = characteristic;
        }
      }

      if (tx == null || rx == null) {
        throw BleException(
          'The device does not expose the ElderCare BLE UART service. '
          'Check that the correct firmware is flashed.',
        );
      }

      _rxCharacteristic = rx;

      await _txSub?.cancel();
      _txSub = tx.onValueReceived.listen(_handleChunk);
      await tx.setNotifyValue(true);

      _reconnectAttempts = 0;
      _lastCommunicationAt = DateTime.now();
      _setState(BleConnectionState.connected);

      await sendCommand(BleCommands.getStatus).catchError((Object _) {});
    } catch (error) {
      _rxCharacteristic = null;
      await _txSub?.cancel();
      _txSub = null;
      _setState(BleConnectionState.disconnected);
      try {
        await device.disconnect();
      } catch (_) {
        // Best-effort cleanup.
      }
      rethrow;
    }
  }

  Future<void> reconnect() async {
    final BluetoothDevice? device = _device;
    if (device == null) {
      throw BleException('No previous device. Scan and connect first.');
    }
    _userDisconnect = false;
    await connect(device);
  }

  Future<void> disconnect() async {
    if (_demoConnected) {
      _demoConnected = false;
      _demo.stop();
      _setState(BleConnectionState.disconnected);
      return;
    }
    _userDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectAttempts = 0;
    await _txSub?.cancel();
    _txSub = null;
    await _connectionSub?.cancel();
    _connectionSub = null;
    _rxCharacteristic = null;
    final BluetoothDevice? device = _device;
    if (device != null) {
      try {
        await device.disconnect();
      } catch (_) {
        // Best-effort cleanup.
      }
    }
    _assembler.reset();
    _setState(BleConnectionState.disconnected);
  }

  void _onUnexpectedDisconnect() {
    _rxCharacteristic = null;
    unawaited(_txSub?.cancel());
    _txSub = null;
    _assembler.reset();
    _setState(BleConnectionState.disconnected);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (!autoReconnect || _device == null || _userDisconnect) return;
    if (_reconnectAttempts >= 6) return;
    final int attempt = ++_reconnectAttempts;
    const List<int> delays = <int>[3, 5, 8, 13, 21, 30];
    final int seconds = delays[(attempt - 1).clamp(0, delays.length - 1)];
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: seconds), () async {
      if (_connectionState == BleConnectionState.connected || _userDisconnect) {
        return;
      }
      try {
        await connect(_device!);
      } catch (_) {
        _scheduleReconnect();
      }
    });
    notifyListeners();
  }

  Future<void> sendCommand(String command) async {
    if (_demoConnected) {
      _lastCommunicationAt = DateTime.now();
      _logController.add('Demo: command "$command" simulated.');
      if (command == BleCommands.getStatus) {
        _demo.refreshStatus();
      }
      notifyListeners();
      return;
    }
    final BluetoothCharacteristic? rx = _rxCharacteristic;
    if (rx == null || _connectionState != BleConnectionState.connected) {
      throw BleException('No device is connected.');
    }
    final List<int> bytes = utf8.encode(
      command.endsWith('\n') ? command : '$command\n',
    );
    try {
      await rx.write(bytes, withoutResponse: false);
    } catch (_) {
      await rx.write(bytes, withoutResponse: true);
    }
    _lastCommunicationAt = DateTime.now();
    notifyListeners();
  }

  void _handleChunk(List<int> chunk) {
    final List<String> lines = _assembler.add(chunk);
    for (final String line in lines) {
      _lastCommunicationAt = DateTime.now();
      _processLine(line);
    }
    if (lines.isNotEmpty) {
      notifyListeners();
    }
  }

  void _processLine(String line) {
    dynamic decoded;
    try {
      decoded = jsonDecode(line);
    } catch (_) {
      _log('Invalid JSON received: $line');
      return;
    }
    if (decoded is! Map<String, dynamic>) {
      _log('Unexpected payload: $line');
      return;
    }

    final String type = (decoded['type'] ?? '').toString().toLowerCase();
    switch (type) {
      case 'sensor':
        final SensorData data = SensorData.fromJson(decoded);
        _lastSensor = data;
        _sensorController.add(data);
        break;
      case 'status':
        final DeviceStatus status = DeviceStatus.fromJson(decoded);
        _lastStatus = status;
        _statusController.add(status);
        break;
      case 'alert':
        final AlertEvent alert = AlertEvent.fromJson(decoded);
        if (_shouldAcceptAlert(alert)) {
          _alertController.add(alert);
        } else {
          _log('Duplicate ${alert.displayType} ignored.');
        }
        break;
      case 'ack':
      case 'error':
        _ackController.add(decoded);
        _log(line);
        break;
      default:
        _log('Unknown message type "$type".');
    }
  }

  bool _shouldAcceptAlert(AlertEvent alert) {
    final String key = '${alert.dedupeKey}:'
        '${alert.deviceTimestamp?.millisecondsSinceEpoch ?? 0}';
    if (_seenAlertKeys.contains(key)) return false;

    final DateTime now = DateTime.now();
    final DateTime? last = _alertCooldowns[alert.dedupeKey];
    if (last != null &&
        now.difference(last) < AppConstants.alertCooldown) {
      return false;
    }

    _seenAlertKeys.add(key);
    if (_seenAlertKeys.length > 50) {
      _seenAlertKeys.removeAt(0);
    }
    _alertCooldowns[alert.dedupeKey] = now;
    return true;
  }

  void _log(String message) {
    if (kDebugMode) {
      debugPrint('[ElderCare BLE] $message');
    }
    _logController.add(message);
  }

  String humanize(Object error) {
    if (error is BleException) return error.message;
    final String text = error.toString().toLowerCase();
    if (text.contains('permission')) {
      return 'Bluetooth permission is missing. Allow "Nearby devices" for '
          'ElderCare One in Android settings.';
    }
    if (text.contains('turned off') || text.contains('bluetooth')) {
      return 'Bluetooth is unavailable. Check that Bluetooth is turned on.';
    }
    if (text.contains('timeout')) {
      return 'The connection timed out. Move closer to the device and try again.';
    }
    if (text.contains('not found') || text.contains('no device')) {
      return 'Device not found. Make sure the ESP32 is powered on and advertising.';
    }
    return 'Something went wrong: $error';
  }

  @override
  void dispose() {
    // The service lives for the whole app session; controllers are not closed
    // here to avoid breaking streams while providers may still be attached.
    super.dispose();
  }
}
