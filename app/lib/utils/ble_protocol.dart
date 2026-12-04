import 'dart:convert';

/// Nordic UART Service UUIDs used by the ElderCare One ESP32 firmware.
class BleUuids {
  BleUuids._();

  static const String service = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
  static const String rx = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';
  static const String tx = '6e400003-b5a3-f393-e0a9-e50e24dcca9e';
}

/// ASCII commands written to the RX characteristic. Every command is one
/// newline-terminated line. The firmware validates the command name.
class BleCommands {
  BleCommands._();

  static const String getStatus = 'GET_STATUS';
  static const String getSensorData = 'GET_SENSOR_DATA';
  static const String testLedRed = 'TEST_LED_RED';
  static const String testLedGreen = 'TEST_LED_GREEN';
  static const String testVibration = 'TEST_VIBRATION';
  static const String stopAlert = 'STOP_ALERT';
  static const String ackAlert = 'ACK_ALERT';

  static String setMotionConfig({
    required double fallThresholdG,
    required double fallJerkG,
  }) {
    return 'SET_MOTION_CONFIG {"fall_threshold_g":${fallThresholdG.toStringAsFixed(2)},'
        '"fall_jerk_g":${fallJerkG.toStringAsFixed(2)}}';
  }
}

/// Reassembles newline-delimited JSON from BLE notifications.
///
/// BLE notifications can split a single JSON message across several packets,
/// or contain several messages. Bytes are buffered until a newline is seen.
/// A bounded buffer prevents unbounded growth from a misbehaving device.
class NdjsonAssembler {
  NdjsonAssembler({this.maxBufferBytes = 16384});

  final int maxBufferBytes;
  final List<int> _buffer = <int>[];

  List<String> add(Iterable<int> chunk) {
    _buffer.addAll(chunk);
    if (_buffer.length > maxBufferBytes) {
      _buffer.removeRange(0, _buffer.length - maxBufferBytes);
    }
    final List<String> lines = <String>[];
    int start = 0;
    for (int i = 0; i < _buffer.length; i++) {
      if (_buffer[i] == 0x0A) {
        final List<int> slice = _buffer.sublist(start, i);
        final String line = utf8
            .decode(slice, allowMalformed: true)
            .replaceAll('\r', '')
            .trim();
        if (line.isNotEmpty) {
          lines.add(line);
        }
        start = i + 1;
      }
    }
    if (start > 0) {
      _buffer.removeRange(0, start);
    }
    return lines;
  }

  void reset() => _buffer.clear();
}
