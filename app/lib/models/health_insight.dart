enum InsightClassification {
  withinRange('Within usual range', 'Within range'),
  belowRange('Lower than usual range', 'Low'),
  aboveRange('Higher than usual range', 'Elevated'),
  repeatedUnusual('Repeated unusual readings', 'Repeated unusual'),
  baselineShift('Change from personal baseline', 'Baseline change'),
  insufficientData('Insufficient or unreliable data', 'Unreliable data');

  const InsightClassification(this.label, this.shortLabel);

  final String label;
  final String shortLabel;

  static InsightClassification fromName(String? name) {
    return InsightClassification.values.firstWhere(
      (InsightClassification c) => c.name == name,
      orElse: () => InsightClassification.insufficientData,
    );
  }
}

enum InsightSeverity { good, attention, warning, insufficient }

/// A rule-based, educational interpretation of the latest readings. This is
/// intentionally not a diagnosis and never invents missing sensor values.
class HealthInsight {
  const HealthInsight({
    required this.classification,
    required this.severity,
    required this.headline,
    required this.summary,
    required this.explanation,
    required this.factors,
    required this.nextSteps,
    required this.trend,
    required this.dataQuality,
    required this.confidence,
    required this.measurementCondition,
    required this.timestamp,
    this.urgentSymptoms = false,
    this.heartRate,
    this.spo2,
    this.age,
    this.baselineBpm,
    this.baselineSamples = 0,
  });

  final InsightClassification classification;
  final InsightSeverity severity;
  final String headline;
  final String summary;
  final String explanation;
  final List<String> factors;
  final List<String> nextSteps;
  final String trend;
  final String dataQuality;
  final String confidence;
  final String measurementCondition;
  final DateTime timestamp;
  final bool urgentSymptoms;
  final int? heartRate;
  final double? spo2;
  final int? age;
  final double? baselineBpm;
  final int baselineSamples;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'classification': classification.name,
      'severity': severity.name,
      'headline': headline,
      'summary': summary,
      'explanation': explanation,
      'factors': factors,
      'next_steps': nextSteps,
      'trend': trend,
      'data_quality': dataQuality,
      'confidence': confidence,
      'measurement_condition': measurementCondition,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'urgent_symptoms': urgentSymptoms,
      'heart_rate': heartRate,
      'spo2': spo2,
      'age': age,
      'baseline_bpm': baselineBpm,
      'baseline_samples': baselineSamples,
    };
  }

  factory HealthInsight.fromJson(Map<String, dynamic> json) {
    List<String> asList(dynamic value) {
      if (value is List) {
        return value.map((dynamic e) => e.toString()).toList();
      }
      return <String>[];
    }

    InsightSeverity parseSeverity(String? name) {
      return InsightSeverity.values.firstWhere(
        (InsightSeverity s) => s.name == name,
        orElse: () => InsightSeverity.insufficient,
      );
    }

    return HealthInsight(
      classification: InsightClassification.fromName(
        json['classification']?.toString(),
      ),
      severity: parseSeverity(json['severity']?.toString()),
      headline: (json['headline'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      explanation: (json['explanation'] ?? '').toString(),
      factors: asList(json['factors']),
      nextSteps: asList(json['next_steps']),
      trend: (json['trend'] ?? 'Not enough data').toString(),
      dataQuality: (json['data_quality'] ?? 'Unknown').toString(),
      confidence: (json['confidence'] ?? 'Low').toString(),
      measurementCondition: (json['measurement_condition'] ?? 'Unknown').toString(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (json['timestamp'] is num) ? (json['timestamp'] as num).toInt() : 0,
      ),
      urgentSymptoms: json['urgent_symptoms'] == true,
      heartRate: (json['heart_rate'] is num)
          ? (json['heart_rate'] as num).toInt()
          : null,
      spo2: (json['spo2'] is num) ? (json['spo2'] as num).toDouble() : null,
      age: (json['age'] is num) ? (json['age'] as num).toInt() : null,
      baselineBpm: (json['baseline_bpm'] is num)
          ? (json['baseline_bpm'] as num).toDouble()
          : null,
      baselineSamples: (json['baseline_samples'] is num)
          ? (json['baseline_samples'] as num).toInt()
          : 0,
    );
  }
}
