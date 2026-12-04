import 'package:flutter/material.dart';

import '../theme.dart';
import 'status_pill.dart';

class ConnectionIndicator extends StatelessWidget {
  const ConnectionIndicator({
    super.key,
    required this.connected,
    required this.stale,
    this.onTap,
    this.deviceName,
  });

  final bool connected;
  final bool stale;
  final VoidCallback? onTap;
  final String? deviceName;

  @override
  Widget build(BuildContext context) {
    final Color color = !connected
        ? AppColors.muted
        : (stale ? AppColors.warning : AppColors.success);
    final String label = !connected
        ? 'Not connected'
        : (stale ? 'Connected · stale data' : 'Connected · live');
    final IconData icon = !connected
        ? Icons.bluetooth_disabled
        : (stale ? Icons.wifi_tethering_error_rounded : Icons.bluetooth_connected);

    final Widget pill = StatusPill(label: label, color: color, icon: icon);

    if (onTap == null) return pill;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: pill,
    );
  }
}
