import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/sensor_reading.dart';
import '../theme.dart';
import '../utils/formatters.dart';

/// Lightweight line chart for heart rate or SpO2. Missing samples are skipped
/// rather than interpolated, and a clear message is shown when there is not
/// enough data to draw a line.
class HealthChart extends StatelessWidget {
  const HealthChart({
    super.key,
    required this.readings,
    required this.metric,
  });

  /// Either "heartRate" or "spo2".
  final String metric;
  final List<SensorReading> readings;

  bool get _isSpo2 => metric == 'spo2';

  List<SensorReading> get _usable {
    return readings.where((SensorReading r) {
      return _isSpo2 ? r.hasSpo2 : r.hasHeartRate;
    }).toList();
  }

  double _value(SensorReading r) =>
      _isSpo2 ? r.spo2! : r.heartRate!.toDouble();

  @override
  Widget build(BuildContext context) {
    final List<SensorReading> usable = _usable;
    if (usable.length < 2) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text(
            'Not enough readings yet to draw a chart.',
            style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final List<SensorReading> window = usable.length > 60
        ? usable.sublist(usable.length - 60)
        : usable;

    final List<FlSpot> spots = <FlSpot>[];
    double minValue = double.infinity;
    double maxValue = -double.infinity;
    for (int i = 0; i < window.length; i++) {
      final double y = _value(window[i]);
      spots.add(FlSpot(i.toDouble(), y));
      if (y < minValue) minValue = y;
      if (y > maxValue) maxValue = y;
    }

    final double lowerBound = _isSpo2
        ? (minValue - 3).clamp(80, 100).toDouble()
        : (minValue - 12).clamp(30, 220).toDouble();
    final double upperBound = _isSpo2
        ? (maxValue + 2).clamp(85, 101).toDouble()
        : (maxValue + 12).clamp(40, 240).toDouble();
    final double range = (upperBound - lowerBound).abs();
    final double interval = range <= 0 ? 1 : range / 4;

    final Color lineColor = _isSpo2 ? const Color(0xFF2563EB) : AppColors.danger;
    final int labelStep = (window.length / 4).ceil().clamp(1, window.length);

    return SizedBox(
      height: 200,
      child: LineChart(
        LineChartData(
          minY: lowerBound,
          maxY: upperBound,
          minX: 0,
          maxX: (window.length - 1).toDouble(),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (double value) => FlLine(
              color: AppColors.border,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 42,
                interval: interval,
                getTitlesWidget: (double value, TitleMeta meta) {
                  return Text(
                    value.round().toString(),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: 1,
                getTitlesWidget: (double value, TitleMeta meta) {
                  final int index = value.round();
                  if (index < 0 ||
                      index >= window.length ||
                      index % labelStep != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      Formatters.clock(window[index].timestamp),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (LineBarSpot spot) => AppColors.primaryDark,
              getTooltipItems: (List<LineBarSpot> touchedSpots) {
                return touchedSpots.map((LineBarSpot spot) {
                  final int index = spot.x.round();
                  final SensorReading? reading =
                      (index >= 0 && index < window.length)
                          ? window[index]
                          : null;
                  final String suffix = _isSpo2 ? '%' : ' bpm';
                  return LineTooltipItem(
                    '${spot.y.toStringAsFixed(0)}$suffix\n'
                    '${reading == null ? '' : Formatters.time(reading.timestamp)}',
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          lineBarsData: <LineChartBarData>[
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.25,
              preventCurveOverShooting: true,
              color: lineColor,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: <Color>[
                    lineColor.withOpacity(0.22),
                    lineColor.withOpacity(0.0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 250),
      ),
    );
  }
}
