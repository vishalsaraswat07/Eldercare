enum AppEventType {
  sosHardware('SOS (hardware)'),
  sosApp('SOS (app)'),
  possibleFall('Possible fall'),
  deviceDisconnected('Device disconnected'),
  deviceReconnected('Device reconnected'),
  caregiverNotification('Caregiver notification'),
  alertAcknowledged('Alert acknowledged'),
  alertCancelled('Alert cancelled'),
  sensorReading('Sensor reading'),
  aiInsight('AI health insight'),
  deviceCommand('Device command'),
  otherAlert('Device alert');

  const AppEventType(this.label);

  final String label;

  static AppEventType fromName(String? name) {
    return AppEventType.values.firstWhere(
      (AppEventType type) => type.name == name,
      orElse: () => AppEventType.sensorReading,
    );
  }
}

/// A chronological history record. History is distinct from the live sensor
/// stream and is stored in SQLite.
class AppEvent {
  const AppEvent({
    this.id,
    required this.type,
    required this.source,
    required this.description,
    required this.timestamp,
    this.notificationStatus = 'none',
    this.acknowledged = false,
  });

  final int? id;
  final AppEventType type;
  final String source;
  final String description;
  final DateTime timestamp;
  final String notificationStatus;
  final bool acknowledged;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'type': type.name,
      'source': source,
      'description': description,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'notification_status': notificationStatus,
      'acknowledged': acknowledged ? 1 : 0,
    };
  }

  factory AppEvent.fromMap(Map<String, Object?> map) {
    return AppEvent(
      id: map['id'] is int ? map['id']! as int : null,
      type: AppEventType.fromName(map['type']?.toString()),
      source: (map['source'] ?? 'unknown').toString(),
      description: (map['description'] ?? '').toString(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        map['timestamp'] is int ? map['timestamp']! as int : 0,
      ),
      notificationStatus: (map['notification_status'] ?? 'none').toString(),
      acknowledged: map['acknowledged'] == 1 || map['acknowledged'] == true,
    );
  }
}
