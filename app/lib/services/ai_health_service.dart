import '../models/health_insight.dart';
import '../models/sensor_reading.dart';

/// Deterministic, local, educational interpretation of wearable readings.
///
/// Design rules (deliberately conservative):
/// - No network calls and no large language model.
/// - Never invents a value that was not measured.
/// - Never diagnoses, never states a disease, never assigns a risk percentage.
/// - Every insight carries a medical disclaimer in the UI.
/// - Reports "insufficient data" instead of guessing.
class AiHealthService {
  const AiHealthService();

  static const Duration _staleAfter = Duration(seconds: 25);
  static const Duration _recentWindow = Duration(minutes: 10);
  static const Duration _baselineWindow = Duration(hours: 24);

  static const List<String> _severeSymptoms = <String>[
    'chest pain',
    'chest tightness',
    'shortness of breath',
    'breathless',
    'cannot breathe',
    'difficulty breathing',
    'fainting',
    'fainted',
    'unconscious',
    'confusion',
    'stroke',
    'face droop',
    'slurred',
    'bleeding',
    'seizure',
    'severe',
  ];

  HealthInsight analyze({
    required List<SensorReading> history,
    required SensorReading? latest,
    required int? age,
    required List<String> conditions,
    required List<String> symptoms,
    required bool deviceConnected,
    required bool emergencyActive,
    DateTime? now,
  }) {
    final DateTime at = now ?? DateTime.now();

    if (emergencyActive) {
      return HealthInsight(
        classification: InsightClassification.insufficientData,
        severity: InsightSeverity.warning,
        headline: 'Emergency mode is active',
        summary:
            'An SOS alert is active. The health insight is paused while the '
            'emergency flow is in progress.',
        explanation:
            'Health insights are informational only. During an emergency, '
            'contacting a caregiver or emergency service is the priority.',
        factors: const <String>['SOS alert active'],
        nextSteps: const <String>[
          'Stay calm and keep the phone nearby.',
          'If there is immediate danger, call your local emergency number.',
        ],
        trend: 'Paused',
        dataQuality: 'Paused during emergency',
        confidence: 'Not applicable',
        measurementCondition: 'Emergency flow active',
        timestamp: at,
      );
    }

    if (!deviceConnected) {
      return HealthInsight(
        classification: InsightClassification.insufficientData,
        severity: InsightSeverity.insufficient,
        headline: 'No live readings',
        summary:
            'The Eldercare device is not connected, so a new reading cannot be '
            'interpreted right now.',
        explanation:
            'No health conclusion is shown without a fresh reading from the '
            'device. Reconnect to start a new measurement.',
        factors: const <String>['Device disconnected'],
        nextSteps: const <String>[
          'Reconnect to the Eldercare device from the Home tab.',
          'If you feel unwell, do not wait for the device; seek help directly.',
        ],
        trend: 'Unavailable',
        dataQuality: 'No live data',
        confidence: 'None',
        measurementCondition: 'Device disconnected',
        timestamp: at,
      );
    }

    if (latest == null) {
      return _insufficient(
        at: at,
        reason: 'No reading has been received yet.',
        factors: const <String>['No sensor data received'],
        age: age,
      );
    }

    if (at.difference(latest.timestamp) > _staleAfter) {
      return _insufficient(
        at: at,
        reason:
            'The last reading is older than ${_staleAfter.inSeconds} seconds.',
        factors: <String>[
          'Last reading at ${latest.timestamp.toIso8601String()}',
        ],
        age: age,
        stale: true,
      );
    }

    final bool hasHr = latest.hasHeartRate;
    final bool hasSpo2 = latest.hasSpo2;
    if (!hasHr && !hasSpo2) {
      return _insufficient(
        at: at,
        reason:
            'The device reported no valid heart rate or oxygen saturation '
            'values. This is common when the sensor is not in steady contact.',
        factors: const <String>['No valid sensor values in the latest packet'],
        age: age,
      );
    }

    final List<SensorReading> recent = history
        .where((SensorReading r) => at.difference(r.timestamp) <= _recentWindow)
        .toList();
    final List<SensorReading> baselineWindow = history
        .where(
            (SensorReading r) => at.difference(r.timestamp) <= _baselineWindow)
        .toList();

    final List<int> baselineHr = baselineWindow
        .where((SensorReading r) => r.hasHeartRate)
        .map((SensorReading r) => r.heartRate!)
        .toList();
    final List<double> baselineSpo2 = baselineWindow
        .where((SensorReading r) => r.hasSpo2)
        .map((SensorReading r) => r.spo2!)
        .toList();

    final bool baselineHrReliable = baselineHr.length >= 8;
    final bool baselineSpo2Reliable = baselineSpo2.length >= 8;
    final double? baselineHrMedian =
        baselineHrReliable ? _median(baselineHr) : null;
    final double? baselineSpo2Median =
        baselineSpo2Reliable ? _median(baselineSpo2) : null;

    final bool motionActive = latest.motion.toLowerCase().contains('movement') ||
        latest.motion.toLowerCase().contains('walk') ||
        latest.motion.toLowerCase().contains('shake');

    final List<String> factors = <String>[];
    final List<String> nextSteps = <String>[];
    InsightClassification classification =
        InsightClassification.withinRange;
    InsightSeverity severity = InsightSeverity.good;
    final List<String> findings = <String>[];

    if (hasHr) {
      final _HrAssessment hr = _assessHeartRate(latest.heartRate!, age);
      factors.add('Heart rate: ${latest.heartRate} bpm');
      if (hr.classification == InsightClassification.belowRange) {
        findings.add(hr.note);
        nextSteps.add(
          'Sit down, stay warm, and re-measure after a few minutes of rest.',
        );
      } else if (hr.classification == InsightClassification.aboveRange) {
        findings.add(hr.note);
        nextSteps.add(
          'Rest quietly for five minutes and re-measure, so activity is not '
          'confused with a resting reading.',
        );
      } else {
        findings.add('Heart rate is within the ${hr.rangeLabel} range.');
      }
      if (baselineHrMedian != null) {
        factors.add(
          'Your recent baseline heart rate is about '
          '${baselineHrMedian.round()} bpm.',
        );
      }
      classification = _worseClassification(classification, hr.classification);
      severity = _worseSeverity(severity, hr.severity);
    } else {
      factors.add('Heart rate: not measured in this reading');
    }

    if (hasSpo2) {
      final _Spo2Assessment sp = _assessSpo2(latest.spo2!);
      factors.add('Oxygen saturation: ${latest.spo2!.round()}%');
      findings.add(sp.note);
      classification = _worseClassification(classification, sp.classification);
      severity = _worseSeverity(severity, sp.severity);
      if (sp.classification != InsightClassification.withinRange) {
        nextSteps.add(
          'Keep the finger still and warm, then repeat the measurement. If it '
          'stays low, contact a healthcare professional.',
        );
      }
      if (baselineSpo2Median != null) {
        factors.add(
          'Your recent baseline oxygen saturation is about '
          '${baselineSpo2Median.toStringAsFixed(0)}%.',
        );
      }
    } else {
      factors.add('Oxygen saturation: not measured in this reading');
    }

    if (hasHr && baselineHrMedian != null) {
      final double delta = latest.heartRate! - baselineHrMedian;
      if (delta.abs() >= _baselineHrDelta(baselineHrMedian)) {
        findings.add(
          'Today\'s heart rate is ${delta > 0 ? 'above' : 'below'} your recent '
          'personal baseline by about ${delta.abs().round()} bpm.',
        );
        classification = _upgradeAttention(classification,
            fallback: InsightClassification.baselineShift);
        severity = _worseSeverity(severity, InsightSeverity.attention);
      }
    }

    if (hasSpo2 && baselineSpo2Median != null) {
      final double delta = latest.spo2! - baselineSpo2Median;
      if (delta <= -4) {
        findings.add(
          'Oxygen saturation is about ${delta.abs().toStringAsFixed(0)} points '
          'below your recent baseline.',
        );
        classification = _upgradeAttention(classification,
            fallback: InsightClassification.baselineShift);
        severity = _worseSeverity(severity, InsightSeverity.attention);
      }
    }

    final int recentUnusual = recent.where(_isUnusual).length;
    if (recentUnusual >= 3) {
      findings.add(
        '$recentUnusual unusual readings were recorded in the last '
        '${_recentWindow.inMinutes} minutes.',
      );
      classification = _upgradeAttention(classification,
          fallback: InsightClassification.repeatedUnusual);
      severity = _worseSeverity(severity, InsightSeverity.attention);
    }

    final List<String> cleanedSymptoms = symptoms
        .map((String s) => s.trim().toLowerCase())
        .where((String s) => s.isNotEmpty)
        .toList();
    final bool severeSymptoms = cleanedSymptoms
        .any((String s) => _severeSymptoms.any((String k) => s.contains(k)));

    if (cleanedSymptoms.isNotEmpty) {
      factors.add('Reported symptoms: ${cleanedSymptoms.join(', ')}');
    } else {
      factors.add('No symptoms were reported.');
    }

    if (severity == InsightSeverity.good && recentUnusual < 3) {
      nextSteps.add(
        'Continue normal activity and keep the device comfortably in contact.',
      );
    }
    nextSteps.add(
      'Repeat the reading while resting to confirm any change.',
    );
    nextSteps.add(
      'If you feel unwell, contact a healthcare professional or your local '
      'emergency number; do not rely on this app alone.',
    );

    String measurementCondition = motionActive
        ? 'Taken during movement — heart rate may be less reliable.'
        : 'Wearable estimate; not a medical-grade measurement.';

    String confidence;
    String dataQuality;
    if (latest.signalQuality != null) {
      factors.add('Sensor signal quality: ${latest.signalQuality}');
    }
    final bool goodSignal =
        (latest.signalQuality ?? '').toLowerCase().contains('good');
    if (hasHr && hasSpo2 && baselineHrReliable && goodSignal) {
      confidence = 'Moderate';
      dataQuality = 'Reasonable — repeated samples and good signal';
    } else if ((hasHr || hasSpo2) && (baselineHrReliable || goodSignal)) {
      confidence = 'Low to moderate';
      dataQuality = 'Limited — few samples or uncertain signal';
    } else {
      confidence = 'Low';
      dataQuality = 'Single reading; not enough history to judge';
    }

    String trend;
    if (baselineHrMedian == null || !hasHr) {
      trend = 'Not enough history for a trend';
    } else {
      final List<SensorReading> recentHr = recent
          .where((SensorReading r) => r.hasHeartRate)
          .toList();
      final double currentAvg = recentHr.isNotEmpty
          ? recentHr
                  .map((SensorReading r) => r.heartRate!)
                  .reduce((int a, int b) => a + b) /
              recentHr.length
          : latest.heartRate!.toDouble();
      final double diff = currentAvg - baselineHrMedian;
      if (diff >= 8) {
        trend = 'Higher than your recent baseline';
      } else if (diff <= -8) {
        trend = 'Lower than your recent baseline';
      } else {
        trend = 'Stable around your recent baseline';
      }
    }

    String headline;
    if (severeSymptoms) {
      headline = 'Your reported symptoms need attention';
      severity = InsightSeverity.warning;
    } else if (severity == InsightSeverity.warning) {
      headline = 'A reading is outside the usual range';
    } else if (severity == InsightSeverity.attention) {
      headline = 'A reading is slightly unusual';
    } else {
      headline = 'Readings look within your usual range';
    }

    final String summary = _buildSummary(
      severeSymptoms: severeSymptoms,
      severity: severity,
      hasHr: hasHr,
      hasSpo2: hasSpo2,
      heartRate: latest.heartRate,
      spo2: latest.spo2,
      findings: findings,
    );

    final String explanation = _buildExplanation(
      age: age,
      hasHr: hasHr,
      hasSpo2: hasSpo2,
      baselineHrReliable: baselineHrReliable,
      baselineSpo2Reliable: baselineSpo2Reliable,
      baselineSamples: baselineHr.length,
      motionActive: motionActive,
    );

    if (severity == InsightSeverity.good) {
      nextSteps.insert(0, 'No action is required from this reading alone.');
    }

    if (conditions.isNotEmpty) {
      factors.add('Health conditions on file: ${conditions.join(', ')}');
    }

    return HealthInsight(
      classification: classification,
      severity: severity,
      headline: headline,
      summary: summary,
      explanation: explanation,
      factors: factors,
      nextSteps: _unique(nextSteps),
      trend: trend,
      dataQuality: dataQuality,
      confidence: confidence,
      measurementCondition: measurementCondition,
      timestamp: at,
      urgentSymptoms: severeSymptoms,
      heartRate: latest.heartRate,
      spo2: latest.spo2,
      age: age,
      baselineBpm: baselineHrMedian,
      baselineSamples: baselineHr.length,
    );
  }

  HealthInsight _insufficient({
    required DateTime at,
    required String reason,
    required List<String> factors,
    required int? age,
    bool stale = false,
  }) {
    return HealthInsight(
      classification: InsightClassification.insufficientData,
      severity: InsightSeverity.insufficient,
      headline: stale ? 'Reading is out of date' : 'Not enough data yet',
      summary: reason,
      explanation:
          'A conclusion is only shown when recent, valid readings exist. '
          'Absence of data is not treated as a normal result.',
      factors: factors,
      nextSteps: const <String>[
        'Check that the sensor is in steady contact with the finger.',
        'Wait for a fresh reading before interpreting anything.',
        'If you feel unwell, seek help directly instead of waiting.',
      ],
      trend: 'Unknown',
      dataQuality: stale ? 'Stale data' : 'Insufficient data',
      confidence: 'None',
      measurementCondition: 'No reliable measurement',
      timestamp: at,
      age: age,
    );
  }

  _HrAssessment _assessHeartRate(int hr, int? age) {
    final int lowerUsual = (age != null && age >= 65) ? 55 : 60;
    final int upperUsual = (age != null && age >= 65) ? 90 : 100;

    if (hr < 50) {
      return _HrAssessment(
        classification: InsightClassification.belowRange,
        severity: InsightSeverity.warning,
        note: 'Heart rate is well below the typical resting range ($hr bpm).',
        rangeLabel: '$lowerUsual–$upperUsual bpm',
      );
    }
    if (hr < lowerUsual) {
      return _HrAssessment(
        classification: InsightClassification.belowRange,
        severity: InsightSeverity.attention,
        note: 'Heart rate is slightly below the typical resting range '
            '($hr bpm).',
        rangeLabel: '$lowerUsual–$upperUsual bpm',
      );
    }
    if (hr > upperUsual + 20) {
      return _HrAssessment(
        classification: InsightClassification.aboveRange,
        severity: InsightSeverity.warning,
        note: 'Heart rate is well above the typical resting range ($hr bpm).',
        rangeLabel: '$lowerUsual–$upperUsual bpm',
      );
    }
    if (hr > upperUsual) {
      return _HrAssessment(
        classification: InsightClassification.aboveRange,
        severity: InsightSeverity.attention,
        note: 'Heart rate is above the typical resting range ($hr bpm).',
        rangeLabel: '$lowerUsual–$upperUsual bpm',
      );
    }
    return _HrAssessment(
      classification: InsightClassification.withinRange,
      severity: InsightSeverity.good,
      note: 'Heart rate is $hr bpm.',
      rangeLabel: '$lowerUsual–$upperUsual bpm',
    );
  }

  _Spo2Assessment _assessSpo2(double spo2) {
    final int value = spo2.round();
    if (value >= 95) {
      return _Spo2Assessment(
        classification: InsightClassification.withinRange,
        severity: InsightSeverity.good,
        note: 'Oxygen saturation is $value%, within the usual range.',
      );
    }
    if (value >= 93) {
      return _Spo2Assessment(
        classification: InsightClassification.belowRange,
        severity: InsightSeverity.attention,
        note: 'Oxygen saturation is slightly low at $value%.',
      );
    }
    if (value >= 90) {
      return _Spo2Assessment(
        classification: InsightClassification.belowRange,
        severity: InsightSeverity.warning,
        note: 'Oxygen saturation is low at $value%.',
      );
    }
    return _Spo2Assessment(
      classification: InsightClassification.belowRange,
      severity: InsightSeverity.warning,
      note: 'Oxygen saturation is well below the usual range at $value%.',
    );
  }

  bool _isUnusual(SensorReading reading) {
    if (reading.hasHeartRate) {
      final int hr = reading.heartRate!;
      if (hr < 50 || hr > 120) return true;
    }
    if (reading.hasSpo2 && reading.spo2! < 93) return true;
    return false;
  }

  double _baselineHrDelta(double baseline) {
    final double relative = baseline * 0.15;
    return relative > 12 ? relative : 12;
  }

  InsightClassification _worseClassification(
    InsightClassification current,
    InsightClassification candidate,
  ) {
    int rank(InsightClassification c) => switch (c) {
          InsightClassification.withinRange => 0,
          InsightClassification.insufficientData => 1,
          InsightClassification.baselineShift => 2,
          InsightClassification.repeatedUnusual => 3,
          InsightClassification.belowRange => 4,
          InsightClassification.aboveRange => 5,
        };

    return rank(candidate) > rank(current) ? candidate : current;
  }

  InsightSeverity _worseSeverity(
    InsightSeverity current,
    InsightSeverity candidate,
  ) {
    int rank(InsightSeverity s) => switch (s) {
          InsightSeverity.good => 0,
          InsightSeverity.insufficient => 1,
          InsightSeverity.attention => 2,
          InsightSeverity.warning => 3,
        };

    return rank(candidate) > rank(current) ? candidate : current;
  }

  InsightClassification _upgradeAttention(
    InsightClassification current, {
    required InsightClassification fallback,
  }) {
    if (current == InsightClassification.belowRange ||
        current == InsightClassification.aboveRange) {
      return current;
    }
    return fallback;
  }

  String _buildSummary({
    required bool severeSymptoms,
    required InsightSeverity severity,
    required bool hasHr,
    required bool hasSpo2,
    required int? heartRate,
    required double? spo2,
    required List<String> findings,
  }) {
    if (severeSymptoms) {
      return 'You reported symptoms that can need urgent medical attention. '
          'This app cannot assess them. Contact a healthcare professional or '
          'your local emergency number now.';
    }
    final StringBuffer buffer = StringBuffer();
    if (hasHr) buffer.write('Heart rate $heartRate bpm');
    if (hasHr && hasSpo2) buffer.write(' · ');
    if (hasSpo2) buffer.write('Oxygen ${spo2!.round()}%');
    if (findings.isNotEmpty) {
      buffer.write('. ');
      buffer.write(findings.first);
    }
    if (severity == InsightSeverity.good) {
      buffer.write(' No unusual pattern is apparent in this estimate.');
    }
    return buffer.toString();
  }

  String _buildExplanation({
    required int? age,
    required bool hasHr,
    required bool hasSpo2,
    required bool baselineHrReliable,
    required bool baselineSpo2Reliable,
    required int baselineSamples,
    required bool motionActive,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.write(
      'This interpretation is generated on the phone by simple rules: it '
      'compares the latest ${hasHr ? 'heart rate' : ''}'
      '${hasHr && hasSpo2 ? ' and ' : ''}'
      '${hasSpo2 ? 'oxygen saturation' : ''} with age-typical ranges',
    );
    if (age == null) {
      buffer.write(' (age not set, so general adult ranges are used)');
    } else {
      buffer.write(' for a person aged $age');
    }
    buffer.write('. ');
    if (baselineHrReliable || baselineSpo2Reliable) {
      buffer.write(
        'It also compares the reading with your own average from '
        '$baselineSamples recent samples.',
      );
    } else {
      buffer.write(
        'There is not yet enough personal history for a baseline comparison.',
      );
    }
    if (motionActive) {
      buffer.write(
        ' Movement was detected, which can raise heart rate and reduce '
        'accuracy.',
      );
    }
    buffer.write(
      ' It is not a diagnosis and it cannot detect every problem. '
      'Wearable sensors, especially oxygen saturation, can be inaccurate.',
    );
    return buffer.toString();
  }

  List<String> _unique(List<String> values) {
    final Set<String> seen = <String>{};
    final List<String> result = <String>[];
    for (final String value in values) {
      if (seen.add(value)) result.add(value);
    }
    return result;
  }

  double _median(List<num> values) {
    final List<num> sorted = List<num>.from(values)..sort();
    final int middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[middle].toDouble();
    return (sorted[middle - 1] + sorted[middle]) / 2.0;
  }
}

class _HrAssessment {
  const _HrAssessment({
    required this.classification,
    required this.severity,
    required this.note,
    required this.rangeLabel,
  });

  final InsightClassification classification;
  final InsightSeverity severity;
  final String note;
  final String rangeLabel;
}

class _Spo2Assessment {
  const _Spo2Assessment({
    required this.classification,
    required this.severity,
    required this.note,
  });

  final InsightClassification classification;
  final InsightSeverity severity;
  final String note;
}
