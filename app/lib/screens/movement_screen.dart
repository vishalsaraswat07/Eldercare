import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_event.dart';
import '../models/sensor_data.dart';
import '../providers/alert_provider.dart';
import '../providers/sensor_provider.dart';
import '../providers/settings_provider.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';
import 'history_screen.dart';

class MovementScreen extends StatelessWidget {
  const MovementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final SensorProvider sensor = context.watch<SensorProvider>();
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final AlertProvider alerts = context.watch<AlertProvider>();
    final SensorData? latest = sensor.latest;
    final bool stale = sensor.isStale;

    final double? magnitudeValue = latest?.magnitude;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Movement'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Fall history',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const HistoryScreen(
                  initialFilter: AppEventType.possibleFall,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: <Widget>[
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.directions_walk,
                        color: AppColors.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Current motion',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            latest?.motionLabel ?? 'Waiting for data',
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (sensor.hasData)
                      StatusPill(
                        label: stale ? 'Stale' : 'Live',
                        color: stale ? AppColors.warning : AppColors.success,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  sensor.lastReceivedAt == null
                      ? 'Connect the device to receive movement data.'
                      : 'Last update ${Formatters.relative(sensor.lastReceivedAt!)}'
                          '${magnitudeValue != null ? ' · ${magnitudeValue.toStringAsFixed(2)} g total acceleration' : ''}',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Accelerometer',
            subtitle: 'Gravity plus body movement, in g',
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              children: <Widget>[
                _AxisRow(
                  label: 'X',
                  value: latest?.accelX,
                  min: -2,
                  max: 2,
                  unit: 'g',
                ),
                const SizedBox(height: 12),
                _AxisRow(
                  label: 'Y',
                  value: latest?.accelY,
                  min: -2,
                  max: 2,
                  unit: 'g',
                ),
                const SizedBox(height: 12),
                _AxisRow(
                  label: 'Z',
                  value: latest?.accelZ,
                  min: -2,
                  max: 2,
                  unit: 'g',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Gyroscope',
            subtitle: 'Rotation, in degrees per second (dps)',
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              children: <Widget>[
                _AxisRow(
                  label: 'X',
                  value: latest?.gyroX,
                  min: -250,
                  max: 250,
                  unit: 'dps',
                ),
                const SizedBox(height: 12),
                _AxisRow(
                  label: 'Y',
                  value: latest?.gyroY,
                  min: -250,
                  max: 250,
                  unit: 'dps',
                ),
                const SizedBox(height: 12),
                _AxisRow(
                  label: 'Z',
                  value: latest?.gyroZ,
                  min: -250,
                  max: 250,
                  unit: 'dps',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Fall detection',
            subtitle: 'A possible fall is not the same as an SOS',
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        latest?.fallDetected == true
                            ? 'The device flagged a possible fall just now.'
                            : (alerts.lastFallAt == null
                                ? 'No possible fall recorded this session.'
                                : 'Last possible fall ${Formatters.relative(alerts.lastFallAt!)}'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (latest != null && latest.magnitude != null) ...<Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.speed,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Total acceleration ${latest.magnitude!.toStringAsFixed(2)} g',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  'Sensitivity is set to ${(settings.fallSensitivity * 100).round()}%. '
                  'The device looks for a sharp impact followed by little '
                  'movement. This is a heuristic, not a medical assessment.',
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => const HistoryScreen(
                          initialFilter: AppEventType.possibleFall,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.list_alt, size: 18),
                    label: const Text('View possible falls'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Movement data is used to detect possible falls and show activity. '
            'It is not a fitness or medical assessment.',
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
}

class _AxisRow extends StatelessWidget {
  const _AxisRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
  });

  final String label;
  final double? value;
  final double min;
  final double max;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final double normalized = value == null
        ? 0
        : ((value! - min) / (max - min)).clamp(0.0, 1.0);

    return Row(
      children: <Widget>[
        SizedBox(
          width: 22,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 10,
              value: normalized,
              backgroundColor: AppColors.border,
              color: AppColors.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 82,
          child: Text(
            value == null ? '—' : '${value!.toStringAsFixed(1)} $unit',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: value == null ? AppColors.muted : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
