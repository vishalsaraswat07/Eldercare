import 'package:flutter/material.dart';

import '../models/app_event.dart';
import '../theme.dart';
import '../utils/event_visuals.dart';
import '../utils/formatters.dart';
import 'soft_card.dart';

class AlertCard extends StatelessWidget {
  const AlertCard({super.key, required this.event, this.onTap});

  final AppEvent event;
  final VoidCallback? onTap;

  String get _statusLabel {
    switch (event.notificationStatus) {
      case 'opened_sms_app':
        return 'SMS app opened';
      case 'failed':
        return 'Notification failed';
      case 'none':
        return '';
      default:
        return event.notificationStatus;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = eventColor(event.type);
    final String status = _statusLabel;

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: accent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(eventIcon(event.type), color: accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        event.type.label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      Formatters.time(event.timestamp),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  event.description,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
                if (status.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Icon(
                        event.notificationStatus == 'failed'
                            ? Icons.error_outline
                            : Icons.check_circle_outline,
                        size: 14,
                        color: event.notificationStatus == 'failed'
                            ? AppColors.danger
                            : AppColors.success,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        status,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
