import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/health_insight.dart';
import '../providers/insight_provider.dart';
import '../theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/section_header.dart';
import '../widgets/soft_card.dart';
import '../widgets/status_pill.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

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
    final InsightProvider provider = context.watch<InsightProvider>();
    final HealthInsight? insight = provider.insight;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Health insight'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh insight',
            icon: provider.isGenerating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: provider.isGenerating
                ? null
                : () => provider.generateNow(),
          ),
        ],
      ),
      body: insight == null
          ? _empty(context)
          : _content(context, insight, provider),
    );
  }

  Widget _empty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.auto_awesome_outlined,
              size: 52,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            const Text(
              'No insight yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Connect the device and wait for a valid reading. The insight is '
              'generated locally from real readings only.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => context.read<InsightProvider>().generateNow(),
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    HealthInsight insight,
    InsightProvider provider,
  ) {
    final Color accent = _severityColor(insight.severity);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: <Widget>[
        SoftCard(
          borderColor: accent.withOpacity(0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  StatusPill(
                    label: insight.classification.label,
                    color: accent,
                    icon: Icons.auto_awesome,
                  ),
                  const Spacer(),
                  Text(
                    Formatters.time(insight.timestamp),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                insight.headline,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                insight.summary,
                style: const TextStyle(fontSize: 15.5, height: 1.45),
              ),
              const SizedBox(height: 12),
              Text(
                insight.explanation,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (insight.factors.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionHeader(title: 'What was considered'),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              children: <Widget>[
                for (final String factor in insight.factors)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.check_circle_outline,
                            size: 17,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            factor,
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (insight.nextSteps.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          const SectionHeader(title: 'Suggested next steps'),
          const SizedBox(height: 10),
          SoftCard(
            color: insight.urgentSymptoms
                ? AppColors.danger.withOpacity(0.06)
                : AppColors.surface,
            borderColor: insight.urgentSymptoms
                ? AppColors.danger.withOpacity(0.35)
                : AppColors.border,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < insight.nextSteps.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        CircleAvatar(
                          radius: 11,
                          backgroundColor: accent.withOpacity(0.15),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            insight.nextSteps[i],
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        const SectionHeader(title: 'Reading context'),
        const SizedBox(height: 10),
        SoftCard(
          child: Column(
            children: <Widget>[
              _DetailRow(label: 'Trend', value: insight.trend),
              _DetailRow(label: 'Data quality', value: insight.dataQuality),
              _DetailRow(label: 'Confidence', value: insight.confidence),
              _DetailRow(
                label: 'Measurement',
                value: insight.measurementCondition,
              ),
              _DetailRow(
                label: 'Latest heart rate',
                value: insight.heartRate == null
                    ? 'Not measured'
                    : '${insight.heartRate} bpm',
              ),
              _DetailRow(
                label: 'Latest oxygen',
                value: insight.spo2 == null
                    ? 'Not measured'
                    : '${insight.spo2!.round()}%',
              ),
              _DetailRow(
                label: 'Personal baseline',
                value: insight.baselineBpm == null
                    ? 'Not enough history'
                    : '${insight.baselineBpm!.round()} bpm from '
                        '${insight.baselineSamples} samples',
              ),
              _DetailRow(
                label: 'Generated',
                value: Formatters.dateTime(insight.timestamp),
                last: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const SectionHeader(title: 'How this works'),
        const SizedBox(height: 10),
        SoftCard(
          color: AppColors.primarySoft,
          borderColor: AppColors.primarySoft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const <Widget>[
              Text(
                'Local rules, no cloud AI',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'This screen compares the latest measured values with typical '
                'ranges and your own recent baseline. It does not use a cloud '
                'AI service, does not diagnose, and never invents a missing '
                'value. If data is missing or stale it says so.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          AppConstants.medicalDisclaimer,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.last = false,
  });

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 118,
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
                    height: 1.35,
                  ),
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
