import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/device_status.dart';
import '../providers/device_provider.dart';
import '../services/ble_service.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';

class DeviceScreen extends StatelessWidget {
  const DeviceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final DeviceProvider device = context.watch<DeviceProvider>();
    final DeviceStatus? status = device.status;
    final Color stateColor = device.isConnected
        ? AppColors.success
        : (device.isConnecting ? AppColors.warning : AppColors.muted);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Device'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh status',
            icon: const Icon(Icons.refresh),
            onPressed: device.isConnected
                ? () => _run(context, device, device.refreshStatus)
                : null,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: stateColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.bluetooth,
                        color: stateColor,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            device.connectionLabel,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            device.deviceName ??
                                'Device name is shown after connecting',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(
                      label: device.isConnected ? 'Linked' : 'Offline',
                      color: stateColor,
                    ),
                  ],
                ),
                if (device.lastError != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline,
                          size: 18,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            device.lastError!,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: device.clearError,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (!device.isBleSupported)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: AppColors.warning,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Bluetooth device connection needs the Android app. '
                            'This browser build shows the full interface and '
                            'history, but it cannot pair with the hardware.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _connectionActions(context, device),
                ),
              ],
            ),
          ),
          if (device.isScanning || device.scanResults.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            const SectionHeader(
              title: 'Devices found',
              subtitle: 'Tap a device to connect',
            ),
            const SizedBox(height: 8),
            for (final DiscoveredDevice found in device.scanResults)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SoftCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  onTap: () => _connect(context, device, found),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.bluetooth_searching),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              found.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'RSSI ${found.rssi} dBm',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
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
            if (device.scanResults.isEmpty)
              const SoftCard(
                child: Text(
                  'No matching device found yet. Make sure the Eldercare device '
                  'is powered on and not connected to another phone.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Diagnostics',
            subtitle: 'Reported by the device, never simulated',
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              children: <Widget>[
                _InfoRow(
                  label: 'Firmware',
                  value: status?.firmwareVersion ?? 'Unknown',
                ),
                _InfoRow(
                  label: 'Protocol',
                  value: status?.protocolVersion ?? 'Unknown',
                ),
                _InfoRow(
                  label: 'MAX30102',
                  value: status == null
                      ? 'Unknown'
                      : (status.max30102 ? 'Detected' : 'Not detected'),
                  ok: status?.max30102,
                ),
                _InfoRow(
                  label: 'MPU6050',
                  value: status == null
                      ? 'Unknown'
                      : (status.mpu6050 ? 'Detected' : 'Not detected'),
                  ok: status?.mpu6050,
                ),
                _InfoRow(
                  label: 'Uptime',
                  value: status?.uptimeLabel ?? 'Unknown',
                ),
                _InfoRow(
                  label: 'Alerts since boot',
                  value: status?.alertCount?.toString() ?? 'Unknown',
                ),
                _InfoRow(
                  label: 'Alarm active',
                  value: status == null
                      ? 'Unknown'
                      : (status.alertActive ? 'Yes' : 'No'),
                  ok: status == null ? null : !status.alertActive,
                ),
                _InfoRow(
                  label: 'SOS button',
                  value: status?.buttonPressed == null
                      ? 'Unknown'
                      : (status!.buttonPressed! ? 'Pressed' : 'Released'),
                ),
                _InfoRow(
                  label: 'Fall thresholds',
                  value: status?.fallThresholdG == null
                      ? 'Unknown'
                      : '${status!.fallThresholdG!.toStringAsFixed(2)} g'
                          '${status.fallJerkG == null ? '' : ' / ${status.fallJerkG!.toStringAsFixed(2)} g jerk'}',
                ),
                _InfoRow(
                  label: 'Status received',
                  value: status?.receivedAt == null
                      ? 'Never'
                      : Formatters.relative(status!.receivedAt),
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(
            title: 'Test commands',
            subtitle: 'Only works while connected',
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: device.isConnected
                            ? () => _run(context, device, device.testRedLed)
                            : null,
                        icon: const Icon(Icons.lightbulb, size: 18),
                        label: const Text('Red LED'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: device.isConnected
                            ? () => _run(context, device, device.testGreenLed)
                            : null,
                        icon: const Icon(Icons.lightbulb_outline, size: 18),
                        label: const Text('Green LED'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: device.isConnected
                        ? () => _run(context, device, device.testVibration)
                        : null,
                    icon: const Icon(Icons.vibration, size: 18),
                    label: const Text('Test vibration motor'),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'The red LED and vibration motor are the local alarm. Test '
                  'them while setting up.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: 'Connection log',
            subtitle: '${device.logs.length} recent entries',
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: device.logs.isEmpty
                ? const Text(
                    'No log entries yet. Connection activity appears here.',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (final String line in device.logs.reversed.take(12))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            line,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              fontFamily: 'monospace',
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _connectionActions(
    BuildContext context,
    DeviceProvider device,
  ) {
    if (!device.isBleSupported) {
      return const <Widget>[
        Text(
          'Device pairing is available in the Android app.',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      ];
    }

    if (device.isConnected) {
      return <Widget>[
        OutlinedButton.icon(
          onPressed: () => _run(context, device, device.disconnect),
          icon: const Icon(Icons.link_off, size: 18),
          label: const Text('Disconnect'),
        ),
      ];
    }

    return <Widget>[
      if (device.hasPreviousDevice)
        FilledButton.icon(
          onPressed: device.isConnecting
              ? null
              : () => _run(context, device, device.reconnect),
          icon: const Icon(Icons.bluetooth_connected, size: 18),
          label: const Text('Reconnect'),
        ),
      if (device.isScanning)
        OutlinedButton.icon(
          onPressed: () => _run(context, device, device.stopScan),
          icon: const Icon(Icons.stop_circle_outlined, size: 18),
          label: const Text('Stop scan'),
        )
      else
        OutlinedButton.icon(
          onPressed: device.isConnecting
              ? null
              : () => _run(context, device, device.startScan),
          icon: const Icon(Icons.search, size: 18),
          label: const Text('Scan for device'),
        ),
    ];
  }

  Future<void> _connect(
    BuildContext context,
    DeviceProvider device,
    DiscoveredDevice found,
  ) async {
    await _run(
      context,
      device,
      () async {
        await device.connect(found);
        await device.refreshStatus();
      },
    );
  }

  Future<void> _run(
    BuildContext context,
    DeviceProvider device,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            device.lastError ?? 'The command could not be completed: $error',
          ),
        ),
      );
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.ok,
    this.last = false,
  });

  final String label;
  final String value;
  final bool? ok;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (ok != null) ...<Widget>[
                Icon(
                  ok! ? Icons.check_circle : Icons.cancel,
                  size: 16,
                  color: ok! ? AppColors.success : AppColors.danger,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (!last) const Divider(height: 1),
      ],
    );
  }
}
