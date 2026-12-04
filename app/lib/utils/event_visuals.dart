import 'package:flutter/material.dart';

import '../models/app_event.dart';
import '../theme.dart';

IconData eventIcon(AppEventType type) {
  switch (type) {
    case AppEventType.sosHardware:
    case AppEventType.sosApp:
      return Icons.sos;
    case AppEventType.possibleFall:
      return Icons.warning_amber_rounded;
    case AppEventType.deviceDisconnected:
      return Icons.bluetooth_disabled;
    case AppEventType.deviceReconnected:
      return Icons.bluetooth_connected;
    case AppEventType.caregiverNotification:
      return Icons.sms_outlined;
    case AppEventType.alertAcknowledged:
      return Icons.check_circle_outline;
    case AppEventType.alertCancelled:
      return Icons.cancel_outlined;
    case AppEventType.sensorReading:
      return Icons.monitor_heart_outlined;
    case AppEventType.aiInsight:
      return Icons.auto_awesome_outlined;
    case AppEventType.deviceCommand:
      return Icons.tune;
    case AppEventType.otherAlert:
      return Icons.notifications_active_outlined;
  }
}

Color eventColor(AppEventType type) {
  switch (type) {
    case AppEventType.sosHardware:
    case AppEventType.sosApp:
      return AppColors.danger;
    case AppEventType.possibleFall:
      return AppColors.warning;
    case AppEventType.deviceDisconnected:
      return AppColors.muted;
    case AppEventType.deviceReconnected:
      return AppColors.success;
    case AppEventType.caregiverNotification:
      return AppColors.primary;
    case AppEventType.alertAcknowledged:
      return AppColors.success;
    case AppEventType.alertCancelled:
      return AppColors.textSecondary;
    case AppEventType.sensorReading:
      return AppColors.primary;
    case AppEventType.aiInsight:
      return AppColors.primary;
    case AppEventType.deviceCommand:
      return AppColors.textSecondary;
    case AppEventType.otherAlert:
      return AppColors.warning;
  }
}
