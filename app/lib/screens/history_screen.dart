import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_event.dart';
import '../providers/history_provider.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/alert_card.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.initialFilter});

  final AppEventType? initialFilter;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const List<AppEventType?> _filters = <AppEventType?>[
    null,
    AppEventType.sosHardware,
    AppEventType.sosApp,
    AppEventType.possibleFall,
    AppEventType.caregiverNotification,
    AppEventType.deviceDisconnected,
    AppEventType.deviceReconnected,
    AppEventType.aiInsight,
    AppEventType.alertAcknowledged,
    AppEventType.alertCancelled,
    AppEventType.deviceCommand,
    AppEventType.otherAlert,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final HistoryProvider history = context.read<HistoryProvider>();
      if (history.filter != widget.initialFilter) {
        history.setFilter(widget.initialFilter);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final HistoryProvider history = context.watch<HistoryProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: history.load,
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (BuildContext context, int index) {
                final AppEventType? type = _filters[index];
                return ChoiceChip(
                  label: Text(type?.label ?? 'All'),
                  selected: history.filter == type,
                  onSelected: (_) => history.setFilter(type),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildBody(context, history)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, HistoryProvider history) {
    if (history.isLoading && history.events.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (history.events.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.history_toggle_off,
                size: 52,
                color: AppColors.textSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                history.filter == null
                    ? 'No events recorded yet'
                    : 'No "${history.filter!.label}" events',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'SOS alerts, possible falls, connection changes and insights '
                'are listed here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: AppColors.textSecondary,
                ),
              ),
              if (history.filter != null) ...<Widget>[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => history.setFilter(null),
                  icon: const Icon(Icons.filter_alt_off, size: 18),
                  label: const Text('Show all events'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final List<Widget> children = <Widget>[];
    DateTime? lastDay;

    for (final AppEvent event in history.events) {
      final DateTime day = DateTime(
        event.timestamp.year,
        event.timestamp.month,
        event.timestamp.day,
      );
      if (lastDay == null || day != lastDay) {
        children.add(
          Padding(
            padding: EdgeInsets.only(
              top: lastDay == null ? 0 : 18,
              bottom: 8,
            ),
            child: Text(
              Formatters.date(event.timestamp),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                letterSpacing: 0.2,
              ),
            ),
          ),
        );
        lastDay = day;
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AlertCard(event: event),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: children,
    );
  }
}
