import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/caregiver.dart';
import '../providers/alert_provider.dart';
import '../providers/caregiver_provider.dart';
import '../providers/settings_provider.dart';
import '../services/location_service.dart';
import '../theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';
import '../widgets/sos_button.dart';
import '../widgets/status_pill.dart';
import 'caregivers_screen.dart';

/// The emergency flow. [overlay] is used by the app-level Stack so an active
/// SOS covers every tab and cannot be dismissed with the back button.
class EmergencyScreen extends StatelessWidget {
  const EmergencyScreen({super.key, this.overlay = false});

  final bool overlay;

  @override
  Widget build(BuildContext context) {
    final AlertProvider alerts = context.watch<AlertProvider>();
    final CaregiverProvider caregivers = context.watch<CaregiverProvider>();
    final SettingsProvider settings = context.watch<SettingsProvider>();

    final Widget body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: <Widget>[
        _PhaseBanner(alerts: alerts),
        const SizedBox(height: 16),
        if (alerts.phase == EmergencyPhase.none)
          ..._buildIdle(context, alerts, caregivers, settings)
        else
          ..._buildActive(context, alerts, caregivers, settings),
        const SizedBox(height: 18),
        _LocationCard(alerts: alerts),
        const SizedBox(height: 16),
        _CaregiverCard(caregivers: caregivers),
        if (alerts.lastFallAt != null) ...<Widget>[
          const SizedBox(height: 16),
          SoftCard(
            color: AppColors.warning.withOpacity(0.08),
            borderColor: AppColors.warning.withOpacity(0.3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'A possible fall was reported '
                    '${Formatters.relative(alerts.lastFallAt!)}. A possible '
                    'fall is not an SOS — check on the person.',
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        const Text(
          AppConstants.medicalDisclaimer,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.35,
            color: AppColors.muted,
          ),
        ),
      ],
    );

    if (overlay) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(child: body),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Emergency')),
      body: body,
    );
  }

  List<Widget> _buildIdle(
    BuildContext context,
    AlertProvider alerts,
    CaregiverProvider caregivers,
    SettingsProvider settings,
  ) {
    return <Widget>[
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'No active alert',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Press the physical SOS button on the device, or use the button '
              'below. An alert shows here, records an event, and prepares a '
              'message for the primary caregiver.',
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            SosButton(enabled: true, onConfirmed: alerts.triggerAppSos),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (!settings.autoOpenSms)
        const SoftCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.info_outline, color: AppColors.textSecondary),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Automatic SMS prompt is off. After an SOS you can still use '
                  '"Share location via SMS" on this screen.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      if (caregivers.caregivers.isEmpty && settings.autoOpenSms) ...<Widget>[
        const SoftCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.warning_amber_rounded, color: AppColors.warning),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'No caregiver is saved yet, so no SMS can be prepared during '
                  'an alert. Add at least one caregiver.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _buildActive(
    BuildContext context,
    AlertProvider alerts,
    CaregiverProvider caregivers,
    SettingsProvider settings,
  ) {
    final bool active = alerts.phase == EmergencyPhase.active;
    final Color accent = active
        ? AppColors.danger
        : (alerts.phase == EmergencyPhase.acknowledged
            ? AppColors.success
            : AppColors.textSecondary);

    return <Widget>[
      SoftCard(
        borderColor: accent.withOpacity(0.45),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                StatusPill(
                  label: active
                      ? 'SOS ACTIVE'
                      : (alerts.phase == EmergencyPhase.acknowledged
                          ? 'Acknowledged'
                          : 'Cancelled'),
                  color: accent,
                  soft: false,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    alerts.activeSince == null
                        ? ''
                        : 'Since ${Formatters.time(alerts.activeSince)}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              active
                  ? 'Someone may need help now.'
                  : (alerts.phase == EmergencyPhase.acknowledged
                      ? 'You marked this alert as handled.'
                      : 'This alert was cancelled.'),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              active
                  ? 'Triggered from ${_sourceLabel(alerts.source)}. '
                      'Check on the person and contact the caregiver.'
                  : (alerts.phase == EmergencyPhase.acknowledged
                      ? 'The on-device alarm was stopped when possible. Call '
                          'the person if you have not confirmed they are safe.'
                      : 'No further notification will be sent for this alert.'),
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            if (active)
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                        minimumSize: const Size(0, 52),
                      ),
                      onPressed: alerts.acknowledge,
                      icon: const Icon(Icons.check),
                      label: const Text('Acknowledge'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.danger),
                        minimumSize: const Size(0, 52),
                      ),
                      onPressed: () => _cancel(context, alerts),
                      icon: const Icon(Icons.close),
                      label: const Text('Cancel alert'),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: alerts.resetToIdle,
                  icon: const Icon(Icons.done_all),
                  label: const Text('Back to normal'),
                ),
              ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: caregivers.caregivers.isEmpty
                        ? null
                        : () => _shareLocation(context, alerts),
                    icon: const Icon(Icons.sms_outlined, size: 18),
                    label: const Text('Share location via SMS'),
                  ),
                ),
              ],
            ),
            if (alerts.smsOpened) ...<Widget>[
              const SizedBox(height: 8),
              const Text(
                'The SMS app was opened. Press Send there — this app cannot '
                'confirm that a message was delivered.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            if (!settings.autoOpenSms) ...<Widget>[
              const SizedBox(height: 8),
              const Text(
                'Automatic SMS prompt is off. Use the button above to prepare '
                'a message.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  String _sourceLabel(String? source) {
    switch (source) {
      case 'app':
        return 'the app';
      case 'device':
      case 'hardware':
        return 'the physical SOS button';
      default:
        return source ?? 'the device';
    }
  }

  Future<void> _cancel(BuildContext context, AlertProvider alerts) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Cancel this alert?'),
        content: const Text(
          'Only cancel if you are sure that nobody needs help. The event stays '
          'in history.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep alert'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel alert'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await alerts.cancelEmergency();
    }
  }

  Future<void> _shareLocation(
    BuildContext context,
    AlertProvider alerts,
  ) async {
    final LocationResult result = await alerts.shareLocationViaSms();
    if (!context.mounted) return;
    if (!result.available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'SMS app opened with the location. Press Send there to deliver it.',
        ),
      ),
    );
  }
}

class _PhaseBanner extends StatelessWidget {
  const _PhaseBanner({required this.alerts});

  final AlertProvider alerts;

  @override
  Widget build(BuildContext context) {
    if (alerts.phase == EmergencyPhase.none) {
      return const SizedBox.shrink();
    }

    final bool active = alerts.phase == EmergencyPhase.active;
    final Color color = active
        ? AppColors.danger
        : (alerts.phase == EmergencyPhase.acknowledged
            ? AppColors.success
            : AppColors.textSecondary);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            active
                ? Icons.warning_rounded
                : (alerts.phase == EmergencyPhase.acknowledged
                    ? Icons.verified_outlined
                    : Icons.info_outline),
            color: color,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  active
                      ? 'EMERGENCY ACTIVE'
                      : (alerts.phase == EmergencyPhase.acknowledged
                          ? 'ALERT ACKNOWLEDGED'
                          : 'ALERT CANCELLED'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  active
                      ? 'Respond, then acknowledge or cancel.'
                      : 'This alert is no longer active.',
                  style: const TextStyle(
                    fontSize: 13.5,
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
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.alerts});

  final AlertProvider alerts;

  @override
  Widget build(BuildContext context) {
    final LocationResult? location = alerts.location;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Your location',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              if (alerts.isLocating)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            alerts.isLocating
                ? 'Getting a GPS fix…'
                : (location == null
                    ? 'No location requested yet.'
                    : location.displayText),
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          if (location != null &&
              location.available &&
              location.fromLastKnown) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              location.message,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: AppColors.warning,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: alerts.isLocating ? null : alerts.refreshLocation,
                icon: const Icon(Icons.my_location, size: 18),
                label: const Text('Refresh'),
              ),
              if (location != null && location.mapsUrl != null)
                OutlinedButton.icon(
                  onPressed: () => _openMaps(context, location.mapsUrl!),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('Open in Maps'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Location is only read on demand. It is used in the prepared SMS '
            'and is not uploaded anywhere by this app.',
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

  Future<void> _openMaps(BuildContext context, String url) async {
    final bool opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open a maps app.')),
      );
    }
  }
}

class _CaregiverCard extends StatelessWidget {
  const _CaregiverCard({required this.caregivers});

  final CaregiverProvider caregivers;

  @override
  Widget build(BuildContext context) {
    final Caregiver? primary = caregivers.primary;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionHeader(
            title: 'Caregiver',
            subtitle: caregivers.caregivers.isEmpty
                ? 'No caregiver saved'
                : '${caregivers.caregivers.length} saved · Primary contact first',
            trailing: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const CaregiversScreen(),
                ),
              ),
              child: Text(caregivers.caregivers.isEmpty ? 'Add' : 'Manage'),
            ),
          ),
          const SizedBox(height: 8),
          if (primary == null)
            const Text(
              'Add a caregiver so an SOS can prepare a message with a phone '
              'number.',
              style: TextStyle(
                fontSize: 14.5,
                height: 1.35,
                color: AppColors.textSecondary,
              ),
            )
          else
            Row(
              children: <Widget>[
                CircleAvatar(
                  backgroundColor: AppColors.primarySoft,
                  child: Text(
                    primary.name.isEmpty ? '?' : primary.name[0].toUpperCase(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        primary.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${primary.relationship.isEmpty ? 'Caregiver' : primary.relationship} · ${primary.phone}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (primary.isPrimary)
                  const StatusPill(
                    label: 'Primary',
                    color: AppColors.primary,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
