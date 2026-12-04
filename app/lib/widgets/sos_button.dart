import 'package:flutter/material.dart';

import '../theme.dart';

/// Large emergency control with an explicit confirmation dialog so a single
/// accidental tap cannot start the emergency flow.
class SosButton extends StatefulWidget {
  const SosButton({
    super.key,
    required this.onConfirmed,
    this.enabled = true,
  });

  final Future<void> Function() onConfirmed;
  final bool enabled;

  @override
  State<SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<SosButton> {
  bool _busy = false;

  Future<void> _confirmAndSend() async {
    if (_busy) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Send SOS alert?'),
          content: const Text(
            'This starts the emergency flow, shares the alert with saved '
            'caregivers and opens the SMS composer if enabled.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                minimumSize: const Size(120, 48),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Send SOS'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await widget.onConfirmed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.enabled && !_busy;

    return Semantics(
      button: true,
      label: 'SOS emergency button',
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFFEF4444), AppColors.danger],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.danger.withOpacity(0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: enabled ? _confirmAndSend : null,
              child: SizedBox(
                height: 84,
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (_busy)
                        const SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            color: Colors.white,
                          ),
                        )
                      else
                        const Icon(Icons.sos, color: Colors.white, size: 36),
                      const SizedBox(width: 12),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const <Widget>[
                          Text(
                            'SOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            'Send an emergency alert',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
