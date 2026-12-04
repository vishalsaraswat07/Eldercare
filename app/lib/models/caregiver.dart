class Caregiver {
  const Caregiver({
    this.id,
    required this.name,
    required this.phone,
    this.relationship = '',
    this.isPrimary = false,
    this.priority = 1,
  });

  final int? id;
  final String name;
  final String phone;
  final String relationship;
  final bool isPrimary;

  /// Lower number means higher emergency contact priority (1 = first).
  final int priority;

  Caregiver copyWith({
    int? id,
    String? name,
    String? phone,
    String? relationship,
    bool? isPrimary,
    int? priority,
  }) {
    return Caregiver(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      relationship: relationship ?? this.relationship,
      isPrimary: isPrimary ?? this.isPrimary,
      priority: priority ?? this.priority,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'phone': phone,
      'relationship': relationship,
      'is_primary': isPrimary ? 1 : 0,
      'priority': priority,
    };
  }

  factory Caregiver.fromMap(Map<String, Object?> map) {
    return Caregiver(
      id: map['id'] is int ? map['id']! as int : null,
      name: (map['name'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      relationship: (map['relationship'] ?? '').toString(),
      isPrimary: map['is_primary'] == 1 || map['is_primary'] == true,
      priority: map['priority'] is num ? (map['priority']! as num).toInt() : 1,
    );
  }
}
