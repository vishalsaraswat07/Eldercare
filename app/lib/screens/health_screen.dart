import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/health_insight.dart';
import '../models/sensor_reading.dart';
import '../providers/insight_provider.dart';
import '../providers/sensor_provider.dart';
import '../providers/settings_provider.dart';
import '../theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/health_chart.dart';
import '../widgets/section_header.dart';
import '../widgets/sensor_card.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';
import 'history_screen.dart';
import 'insights_screen.dart';
import 'profile_screen.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  String _metric = 'heartRate';

  Color _severityColor(InsightSeverity severity) {
    switch (severity) {
      case InsightSeverity.good:
        return AppColors.success;
      case InsightSeverity.attention:
        return AppColors.warning;
      case InsightSeverity.warning:
        return AppColors.danger;
      case InsightSeverity.insufficient:
        return AppColors.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final SensorProvider sensor = context.watch<SensorProvider>();
    final InsightProvider insightProvider = context.watch<InsightProvider>();
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final bool stale = sensor.isStale;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Health'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Health history',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const HistoryScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: <Widget>[
          SectionHeader(
            title: 'Latest reading',
            subtitle: sensor.lastReceivedAt == null
                ? 'No reading received yet'
                : (stale
                    ? 'Stale — last received ${Formatters.relative(sensor.lastReceivedAt!)}'
                    : 'Received ${Formatters.time(sensor.lastReceivedAt!)}'),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: SensorCard(
                  title: 'Heart rate',
                  value: sensor.heartRate?.toString() ?? '--',
                  unit: 'bpm',
                  icon: Icons.favorite_border,
                  accent: AppColors.danger,
                  stale: stale && sensor.hasData,
                  subtitle: 'Wearable estimate',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SensorCard(
                  title: 'Oxygen',
                  value: sensor.spo2?.round().toString() ?? '--',
                  unit: '%',
                  icon: Icons.air,
                  accent: const Color(0xFF2563EB),
                  stale: stale && sensor.hasData,
                  subtitle: 'Approximate SpO₂',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Trend',
            subtitle: 'Only real readings are plotted; missing samples are skipped.',
            trailing: SegmentedButton<String>(
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
              ),
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(
                  value: 'heartRate',
                  label: Text('HR'),
                ),
                ButtonSegment<String>(
                  value: 'spo2',
                  label: Text('SpO₂'),
                ),
              ],
              selected: <String>{_metric},
              onSelectionChanged: (Set<String> selection) {
                setState(() => _metric = selection.first);
              },
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _metric == 'spo2' ? 'Oxygen saturation' : 'Heart rate',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                HealthChart(readings: sensor.history, metric: _metric),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Health insight',
            subtitle: 'Educational, generated on the phone',
            trailing: TextButton(
              onPressed: insightProvider.isGenerating
                  ? null
                  : () => insightProvider.generateNow(),
              child: insightProvider.isGenerating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Refresh'),
            ),
          ),
          const SizedBox(height: 10),
          _buildInsightCard(context, insightProvider, settings),
          const SizedBox(height: 16),
          _buildRecentReadings(sensor),
          const SizedBox(height: 18),
          _buildAboutCard(),
          const SizedBox(height: 14),
          const Text(
            AppConstants.medicalDisclaimer,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInsightCard(
    BuildContext context,
    InsightProvider provider,
    SettingsProvider settings,
  ) {
    final HealthInsight? insight = provider.insight;
    if (insight == null) {
      return const SoftCard(
        child: Text(
          'No insight yet. A valid reading is needed before anything is shown.',
          style: TextStyle(fontSize: 15, height: 1.35),
        ),
      );
    }

    final Color accent = _severityColor(insight.severity);

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusPill(
                label: insight.classification.label,
                color: accent,
                icon: Icons.auto_awesome,
              ),
              const Spacer(),
              Text(
                Formatters.time(insight.timestamp),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            insight.headline,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            insight.summary,
            style: const TextStyle(fontSize: 15.5, height: 1.4),
          ),
          if (insight.factors.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            for (final String factor in insight.factors.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Icon(
                        Icons.circle,
                        size: 6,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        factor,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const InsightsScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Full insight'),
                ),
              ),
            ],
          ),
          if (settings.age == null) ...<Widget>[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const ProfileScreen(),
                ),
              ),
              icon: const Icon(Icons.person_outline, size: 18),
              label: const Text('Add your age for age-aware ranges'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentReadings(SensorProvider sensor) {
    final List<SensorReading> readings = sensor.history
        .where((SensorReading r) => r.hasHeartRate || r.hasSpo2)
        .toList()
        .reversed
        .take(6)
        .toList();

    if (readings.isEmpty) {
      return const SizedBox.shrink();
    }

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Recent readings',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final SensorReading reading in readings)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 74,
                    child: Text(
                      Formatters.time(reading.timestamp),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${reading.hasHeartRate ? '${reading.heartRate} bpm' : '— bpm'}'
                      '   ${reading.hasSpo2 ? '${reading.spo2!.round()}%' : '— %'}',
                      style: const TextStyle(fontSize: 14.5),
                    ),
                  ),
                  Text(
                    reading.motionLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAboutCard() {
    return SoftCard(
      color: AppColors.primarySoft,
      borderColor: AppColors.primarySoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const <Widget>[
          Text(
            'About these numbers',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 6),
          Text(
            'The MAX30102 is a small wearable sensor. Heart rate and oxygen '
            'values are estimates and can be wrong, especially with movement, '
            'cold fingers or poor contact. If a number worries you, repeat the '
            'measurement at rest and consult a healthcare professional.',
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
