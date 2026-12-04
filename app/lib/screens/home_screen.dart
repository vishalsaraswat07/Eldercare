import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/health_insight.dart';
import '../models/sensor_data.dart';
import '../providers/alert_provider.dart';
import '../providers/caregiver_provider.dart';
import '../providers/device_provider.dart';
import '../providers/insight_provider.dart';
import '../providers/sensor_provider.dart';
import '../providers/settings_provider.dart';
import '../services/ble_service.dart';
import '../theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/sos_button.dart';
import '../widgets/status_pill.dart';
import 'caregivers_screen.dart';
import 'device_screen.dart';
import 'history_screen.dart';
import 'insights_screen.dart';
import 'main_shell.dart';
import 'profile_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _startScan(BuildContext context, DeviceProvider device) async {
    try {
      await device.startScan();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(device.lastError ?? error.toString())),
      );
    }
  }

  Future<void> _connect(
    BuildContext context,
    DeviceProvider device,
    DiscoveredDevice target,
  ) async {
    try {
      await device.connect(target);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connected to ${target.name}.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(device.lastError ?? error.toString())),
      );
    }
  }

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
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final DeviceProvider device = context.watch<DeviceProvider>();
    final SensorProvider sensor = context.watch<SensorProvider>();
    final InsightProvider insightProvider = context.watch<InsightProvider>();
    final CaregiverProvider caregivers = context.watch<CaregiverProvider>();
    final AlertProvider alerts = context.watch<AlertProvider>();

    final bool stale = sensor.isStale;
    final String updatedLabel = sensor.lastReceivedAt == null
        ? 'Waiting for the first reading'
        : (stale
            ? 'Last reading ${Formatters.relative(sensor.lastReceivedAt!)}'
            : 'Updated ${Formatters.time(sensor.lastReceivedAt!)}');

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 28),
        children: <Widget>[
          _Header(
            name: settings.displayName,
            connected: device.isConnected,
            stale: stale,
            onHistory: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const HistoryScreen(),
              ),
            ),
            onCaregivers: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const CaregiversScreen(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _VitalsCard(sensor: sensor, stale: stale),
                const SizedBox(height: 16),
                SosButton(
                  onConfirmed: () async {
                    await alerts.triggerAppSos();
                  },
                ),
                const SizedBox(height: 18),
                _DeviceCard(
                  device: device,
                  stale: stale,
                  onScan: () => _startScan(context, device),
                  onConnect: (DiscoveredDevice d) =>
                      _connect(context, device, d),
                  onOpen: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const DeviceScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                _SectionTitle(
                  title: 'Live readings',
                  subtitle: updatedLabel,
                  action: 'Details',
                  onAction: () => MainShellJump.toHealth(context),
                ),
                const SizedBox(height: 12),
                _MetricRow(sensor: sensor, stale: stale),
                const SizedBox(height: 12),
                _MotionTile(sensor: sensor, stale: stale),
                const SizedBox(height: 22),
                _SectionTitle(
                  title: 'Health insight',
                  subtitle: 'Local, rule-based interpretation',
                  action: 'Open',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const InsightsScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _InsightCard(
                  provider: insightProvider,
                  severityColor: _severityColor,
                  onOpen: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const InsightsScreen(),
                    ),
                  ),
                ),
                if (settings.age == null) ...<Widget>[
                  const SizedBox(height: 12),
                  _SoftBanner(
                    icon: Icons.info_outline,
                    text: 'Add an age in your profile so ranges can be '
                        'age-aware.',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            const ProfileScreen(),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                _SectionTitle(
                  title: 'Emergency contact',
                  action: 'Manage',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          const CaregiversScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _CaregiverCard(caregivers: caregivers),
                const SizedBox(height: 18),
                const Text(
                  AppConstants.medicalDisclaimer,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.connected,
    required this.stale,
    required this.onHistory,
    required this.onCaregivers,
  });

  final String name;
  final bool connected;
  final bool stale;
  final VoidCallback onHistory;
  final VoidCallback onCaregivers;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF4F46E5), Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Hello, $name',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      Formatters.date(DateTime.now()),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.white.withOpacity(0.82),
                      ),
                    ),
                  ],
                ),
              ),
              _HeaderIcon(icon: Icons.history, onTap: onHistory),
              const SizedBox(width: 8),
              _HeaderIcon(icon: Icons.people_outline, onTap: onCaregivers),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              StatusPill(
                label: connected
                    ? (stale ? 'Connected · stale' : 'Connected · live')
                    : 'Not connected',
                color: connected ? AppColors.success : AppColors.muted,
                icon: connected
                    ? Icons.bluetooth_connected
                    : Icons.bluetooth_disabled,
              ),
              const SizedBox(width: 8),
              if (AppConstants.demoMode)
                const StatusPill(
                  label: 'Demo data',
                  color: Colors.white,
                  soft: true,
                  icon: Icons.science_outlined,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.16),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

class _VitalsCard extends StatelessWidget {
  const _VitalsCard({required this.sensor, required this.stale});

  final SensorProvider sensor;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final SensorData? latest = sensor.latest;
    final bool hasHr = latest?.hasHeartRate ?? false;
    final bool hasSpo2 = latest?.hasSpo2 ?? false;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF4F46E5).withOpacity(0.07),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                'Current vitals',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              if (stale && sensor.hasData)
                const Icon(
                  Icons.history_toggle_off,
                  size: 18,
                  color: AppColors.warning,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              _Vital(
                icon: Icons.favorite_rounded,
                color: AppColors.danger,
                value: hasHr ? '${latest!.heartRate}' : '--',
                unit: 'bpm',
                label: 'Heart rate',
              ),
              Container(
                width: 1,
                height: 54,
                color: AppColors.border,
              ),
              _Vital(
                icon: Icons.air_rounded,
                color: AppColors.accent,
                value: hasSpo2 ? '${latest!.spo2!.round()}' : '--',
                unit: '%',
                label: 'Oxygen',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Vital extends StatelessWidget {
  const _Vital({
    required this.icon,
    required this.color,
    required this.value,
    required this.unit,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    final bool empty = value == '--';
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 9),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                value,
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                  letterSpacing: -1,
                  color: empty ? AppColors.muted : AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
              if (!empty)
                Text(
                  unit,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.sensor, required this.stale});

  final SensorProvider sensor;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final SensorData? latest = sensor.latest;
    final double? magnitude = latest?.magnitude;

    return Row(
      children: <Widget>[
        Expanded(
          child: _MiniTile(
            icon: Icons.speed_rounded,
            color: AppColors.primary,
            label: 'Acceleration',
            value: magnitude == null ? '--' : magnitude.toStringAsFixed(2),
            unit: 'g',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MiniTile(
            icon: Icons.sensors_rounded,
            color: AppColors.accent,
            label: 'Signal',
            value: latest?.signalQuality?.toUpperCase() ?? '--',
            unit: '',
          ),
        ),
      ],
    );
  }
}

class _MiniTile extends StatelessWidget {
  const _MiniTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.unit,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final bool empty = value == '--';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: empty ? AppColors.muted : AppColors.textPrimary,
                ),
              ),
              if (unit.isNotEmpty && !empty) ...<Widget>[
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MotionTile extends StatelessWidget {
  const _MotionTile({required this.sensor, required this.stale});

  final SensorProvider sensor;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final SensorData? latest = sensor.latest;
    final bool fall = latest?.fallDetected ?? false;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fall ? AppColors.dangerSoft : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: fall ? AppColors.danger.withOpacity(0.35) : AppColors.border,
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: (fall ? AppColors.danger : AppColors.primary)
                  .withOpacity(0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              fall ? Icons.warning_amber_rounded : Icons.directions_walk,
              color: fall ? AppColors.danger : AppColors.primary,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Movement',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  latest?.motionLabel ?? 'Waiting for data',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (fall) ...<Widget>[
                  const SizedBox(height: 3),
                  const Text(
                    'The device flagged a possible fall just now.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (stale && latest != null)
            const Icon(
              Icons.history_toggle_off,
              color: AppColors.warning,
              size: 20,
            ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.subtitle,
    this.action,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: AppColors.textPrimary,
                ),
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action!),
          ),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.provider,
    required this.severityColor,
    required this.onOpen,
  });

  final InsightProvider provider;
  final Color Function(InsightSeverity) severityColor;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final HealthInsight? insight = provider.insight;
    if (insight == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          children: <Widget>[
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Preparing a first insight…',
                style: TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      );
    }

    final Color accent = severityColor(insight.severity);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  StatusPill(
                    label: insight.classification.shortLabel,
                    color: accent,
                    icon: Icons.auto_awesome,
                  ),
                  const Spacer(),
                  Text(
                    Formatters.time(insight.timestamp),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                insight.headline,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                insight.summary,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoftBanner extends StatelessWidget {
  const _SoftBanner({
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              Icon(icon, color: AppColors.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(fontSize: 13.5, height: 1.35),
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaregiverCard extends StatelessWidget {
  const _CaregiverCard({required this.caregivers});

  final CaregiverProvider caregivers;

  @override
  Widget build(BuildContext context) {
    final String? name = caregivers.primary?.name;
    final String? phone = caregivers.primary?.phone;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.contact_phone_outlined,
                color: AppColors.primary),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name ?? 'No caregiver saved',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  phone ?? 'Add one so an SOS can prepare an SMS.',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const CaregiversScreen(),
              ),
            ),
            child: Text(name == null ? 'Add' : 'Edit'),
          ),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.stale,
    required this.onScan,
    required this.onConnect,
    required this.onOpen,
  });

  final DeviceProvider device;
  final bool stale;
  final VoidCallback onScan;
  final void Function(DiscoveredDevice) onConnect;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: device.isConnected
                      ? AppColors.successSoft
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  device.isConnected
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_searching,
                  color: device.isConnected
                      ? AppColors.success
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Eldercare device',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      device.isConnected
                          ? (device.deviceName ?? AppConstants.bleDeviceName)
                          : device.connectionLabel,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (device.isConnected)
                TextButton(
                  onPressed: () async {
                    await device.disconnect();
                  },
                  child: const Text('Disconnect'),
                ),
            ],
          ),
          if (device.isConnected) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                StatusPill(
                  label: 'MAX30102 ${device.status?.max30102 == true ? 'ready' : 'n/a'}',
                  color: device.status?.max30102 == true
                      ? AppColors.success
                      : AppColors.muted,
                  icon: Icons.monitor_heart_outlined,
                ),
                StatusPill(
                  label: 'MPU6050 ${device.status?.mpu6050 == true ? 'ready' : 'n/a'}',
                  color: device.status?.mpu6050 == true
                      ? AppColors.success
                      : AppColors.muted,
                  icon: Icons.speed,
                ),
                if (device.status?.firmwareVersion != null)
                  StatusPill(
                    label: 'FW ${device.status!.firmwareVersion}',
                    color: AppColors.primary,
                    icon: Icons.memory,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Device status and tests'),
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 12),
            if (device.isConnecting)
              const Row(
                children: <Widget>[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Text('Connecting…', style: TextStyle(fontSize: 15)),
                ],
              )
            else if (device.isScanning)
              Row(
                children: <Widget>[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Looking for your device…',
                      style: TextStyle(fontSize: 15),
                    ),
                  ),
                  TextButton(
                    onPressed: device.stopScan,
                    child: const Text('Stop'),
                  ),
                ],
              )
            else
              FilledButton.icon(
                onPressed: onScan,
                icon: const Icon(Icons.bluetooth_searching),
                label: Text(
                  AppConstants.demoMode
                      ? 'Connect demo device'
                      : 'Scan for device',
                ),
              ),
            if (device.lastError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                device.lastError!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 13.5,
                  height: 1.3,
                ),
              ),
            ],
            if (device.scanResults.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              for (final DiscoveredDevice found in device.scanResults)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Material(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onConnect(found),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.bluetooth,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${found.name} · ${found.rssi} dBm',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ] else if (!device.isScanning) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                AppConstants.demoMode
                    ? 'The browser cannot reach Bluetooth, so this build '
                        'simulates a fully connected device.'
                    : 'Power on the device and keep it close. Only devices '
                        'advertising Eldercare are listed.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.3,
                ),
              ),
            ],
            if (device.hasPreviousDevice) ...<Widget>[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => device.reconnect(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Reconnect'),
                ),
              ),
            ],
            if (stale) ...<Widget>[
              const SizedBox(height: 4),
              const Text(
                'Values may be old; they are marked as stale, not live.',
                style: TextStyle(fontSize: 12.5, color: AppColors.warning),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Small helper to switch the bottom tab from a nested page.
class MainShellJump {
  MainShellJump._();

  static void toHealth(BuildContext context) {
    MainShell.tabIndex.value = 1;
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }
}
