import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/caregiver_provider.dart';
import '../providers/device_provider.dart';
import '../providers/sensor_provider.dart';
import '../providers/settings_provider.dart';
import '../services/storage_service.dart';
import '../theme.dart';
import '../utils/ble_protocol.dart';
import '../utils/constants.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';
import 'caregivers_screen.dart';
import 'device_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double _sensitivity = 0.5;

  @override
  void initState() {
    super.initState();
    _sensitivity = context.read<SettingsProvider>().fallSensitivity;
  }

  String get _sensitivityLabel {
    if (_sensitivity < 0.34) return 'Low';
    if (_sensitivity < 0.67) return 'Balanced';
    return 'High';
  }

  double get _thresholdG => 2.4 - 1.4 * _sensitivity;
  double get _jerkG => 3.4 - 1.8 * _sensitivity;

  @override
  Widget build(BuildContext context) {
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final DeviceProvider device = context.watch<DeviceProvider>();
    final CaregiverProvider caregivers = context.watch<CaregiverProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: <Widget>[
          const SectionHeader(title: 'Profile'),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: <Widget>[
                _NavTile(
                  icon: Icons.person_outline,
                  title: 'Personal profile',
                  subtitle: settings.hasProfile
                      ? '${settings.displayName}'
                          '${settings.age == null ? '' : ' · ${settings.age} years'}'
                      : 'Name and age not set',
                  onTap: () => _push(context, const ProfileScreen()),
                ),
                const Divider(height: 1),
                _NavTile(
                  icon: Icons.people_outline,
                  title: 'Caregivers',
                  subtitle: caregivers.caregivers.isEmpty
                      ? 'No caregiver saved'
                      : '${caregivers.caregivers.length} of '
                          '${AppConstants.maxCaregivers} saved',
                  onTap: () => _push(context, const CaregiversScreen()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Device',
            subtitle: 'Connection, firmware status and test commands',
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: _NavTile(
              icon: Icons.bluetooth,
              title: 'Device & diagnostics',
              subtitle: device.connectionLabel,
              trailing: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: device.isConnected
                      ? AppColors.success
                      : AppColors.muted,
                ),
              ),
              onTap: () => _push(context, const DeviceScreen()),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Alerts'),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: <Widget>[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Notifications'),
                  subtitle: const Text(
                    'Emergency, fall and connection alerts',
                  ),
                  value: settings.notificationsEnabled,
                  onChanged: settings.setNotificationsEnabled,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Open SMS after an SOS'),
                  subtitle: const Text(
                    'Prepares a message for the primary caregiver. You still '
                    'press Send in the SMS app.',
                  ),
                  value: settings.autoOpenSms,
                  onChanged: settings.setAutoOpenSms,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Automatic reconnect'),
                  subtitle: const Text(
                    'Tries to reconnect to the last device after a drop.',
                  ),
                  value: settings.autoReconnect,
                  onChanged: settings.setAutoReconnect,
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              'Fall sensitivity',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            _sensitivityLabel,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _sensitivity,
                        divisions: 10,
                        label: _sensitivityLabel,
                        onChanged: (double value) =>
                            setState(() => _sensitivity = value),
                        onChangeEnd: _applySensitivity,
                      ),
                      Text(
                        'Changes the impact threshold used on the device '
                        '(about ${_thresholdG.toStringAsFixed(2)} g and '
                        '${_jerkG.toStringAsFixed(2)} g of jerk). High is more '
                        'likely to flag movement as a possible fall.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Privacy & data'),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: <Widget>[
                _NavTile(
                  icon: Icons.history,
                  title: 'Event history',
                  subtitle: 'SOS, falls, connection and insight events',
                  onTap: () => _push(context, const HistoryScreen()),
                ),
                const Divider(height: 1),
                _NavTile(
                  icon: Icons.monitor_heart_outlined,
                  title: 'Clear sensor history',
                  subtitle: 'Keeps events, caregivers and profile',
                  onTap: () => _clearSensors(context),
                ),
                const Divider(height: 1),
                _NavTile(
                  icon: Icons.delete_outline,
                  title: 'Delete all stored data',
                  subtitle: 'Events, readings, insights and caregivers',
                  danger: true,
                  onTap: () => _clearEverything(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'About'),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  AppConstants.appName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppConstants.tagline,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                const _AboutRow(
                  label: 'BLE protocol',
                  value: 'v${AppConstants.protocolVersion}',
                ),
                const _AboutRow(
                  label: 'Data storage',
                  value: 'On this phone only',
                ),
                const _AboutRow(
                  label: 'Health insight',
                  value: 'Local rules, not an AI cloud service',
                ),
                const SizedBox(height: 12),
                const Text(
                  AppConstants.medicalDisclaimer,
                  style: TextStyle(
                    fontSize: 12.5,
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

  Future<void> _applySensitivity(double value) async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    final DeviceProvider device = context.read<DeviceProvider>();
    await settings.setFallSensitivity(value);
    if (!mounted) return;

    if (!device.isConnected) {
      _snack(
        'Sensitivity saved. Connect the device to apply it on the hardware.',
      );
      return;
    }
    try {
      await device.sendCommand(
        BleCommands.setMotionConfig(
          fallThresholdG: _thresholdG,
          fallJerkG: _jerkG,
        ),
      );
      if (mounted) {
        _snack('Sensitivity saved and sent to the device.');
      }
    } catch (error) {
      if (mounted) {
        _snack(
          'Sensitivity saved on the phone, but sending it to the device '
          'failed: ${device.lastError ?? error}',
        );
      }
    }
  }

  Future<void> _clearSensors(BuildContext context) async {
    final bool confirmed = await _confirm(
      context,
      title: 'Clear sensor history?',
      message: 'This removes stored heart rate, oxygen and movement readings. '
          'Event history and caregivers stay.',
      confirmLabel: 'Clear readings',
    );
    if (!confirmed || !context.mounted) return;

    await context.read<StorageService>().clearSensorReadings();
    context.read<SensorProvider>().clearHistory();
    if (!context.mounted) return;
    _snack('Sensor history cleared.');
  }

  Future<void> _clearEverything(BuildContext context) async {
    final bool confirmed = await _confirm(
      context,
      title: 'Delete all stored data?',
      message: 'This removes events, sensor readings, saved insights and '
          'caregivers. Your name and preferences are kept. This cannot be '
          'undone.',
      confirmLabel: 'Delete data',
    );
    if (!confirmed || !context.mounted) return;

    final StorageService storage = context.read<StorageService>();
    await storage.clearAllData();
    if (!context.mounted) return;
    context.read<SensorProvider>().clearHistory();
    await context.read<CaregiverProvider>().load();
    if (!context.mounted) return;
    _snack('Stored data deleted.');
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext context) => screen),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Color color = danger ? AppColors.danger : AppColors.textPrimary;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: danger ? AppColors.danger : AppColors.primary),
      title: Text(
        title,
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
      ),
      trailing: trailing ??
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
      onTap: onTap,
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
