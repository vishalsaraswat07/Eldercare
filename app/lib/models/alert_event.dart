/// An alert delivered over BLE (SOS or possible fall).
class AlertEvent {
  const AlertEvent({
    required this.type,
    required this.source,
    required this.receivedAt,
    this.deviceTimestamp,
  });

  final String type;
  final String source;
  final DateTime receivedAt;
  final DateTime? deviceTimestamp;

  bool get isSos {
    final String t = type.toUpperCase();
    return t == 'SOS' || t == 'PANIC' || t == 'EMERGENCY';
  }

  bool get isFall => type.toUpperCase().contains('FALL');

  String get displayType {
    if (isSos) return 'SOS';
    if (isFall) return 'Possible fall';
    return type;
  }

  /// Used to suppress duplicate notifications caused by repeated BLE packets
  /// or physical button bounce.
  String get dedupeKey {
    if (isSos) return 'SOS';
    if (isFall) return 'POSSIBLE_FALL';
    return type.toUpperCase();
  }

  factory AlertEvent.fromJson(Map<String, dynamic> json) {
    DateTime? deviceTimestamp;
    final dynamic raw = json['timestamp'];
    if (raw is num) {
      final int seconds = raw.toInt();
      if (seconds > 1000000000) {
        deviceTimestamp = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
      }
    }
    return AlertEvent(
      type: (json['event'] ?? json['alert'] ?? 'UNKNOWN').toString(),
      source: (json['source'] ?? 'hardware').toString(),
      receivedAt: DateTime.now(),
      deviceTimestamp: deviceTimestamp,
    );
  }
}
