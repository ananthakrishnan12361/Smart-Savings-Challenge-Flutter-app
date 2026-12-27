import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/money/currency.dart';
import '../../../../core/money/money.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../domain/engines/analytics_engine.dart';

const _anim = Duration(milliseconds: 600);

/// Rounds the chart's top to a "nice" multiple so axis labels read ₹50, ₹100...
/// instead of ₹78.77. Returns (top, interval); four grid intervals.
(double, double) _niceScale(int maxMinor) {
  if (maxMinor <= 0) return (100, 25);
  final raw = maxMinor * 1.05 / 4;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final interval = [
    1,
    2,
    2.5,
    5,
    10,
  ].map((m) => m * mag).firstWhere((v) => v >= raw);
  return (interval * 4, interval);
}

String _axis(num minor, Currency c) =>
    Money(minor.round(), c).format(compact: true);

String _bucketLabel(AnalyticsBucket b, Granularity g) => switch (g) {
  Granularity.day => DateFormat('d MMM').format(b.start),
  Granularity.week =>
    '${DateFormat('d MMM').format(b.start)} – ${DateFormat('d MMM').format(b.end)}',
  Granularity.month => DateFormat('MMM yyyy').format(b.start),
};

String _short(AnalyticsBucket b, Granularity g) => switch (g) {
  Granularity.day => '${b.start.day}',
  Granularity.week => DateFormat('d/M').format(b.start),
  Granularity.month => DateFormat('MMM').format(b.start),
};

/// Stacked savings + investment bars per day / week / month.
class SavingsBarChart extends StatelessWidget {
  const SavingsBarChart({
    super.key,
    required this.report,
    required this.currency,
  });
  final AnalyticsReport report;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final b = report.buckets;
    final maxY = b.fold<int>(0, (m, e) => math.max(m, e.netMinor));
    final (top, interval) = _niceScale(maxY);
    // Show roughly eight x labels whatever the number of bars.
    final step = (b.length / 8).ceil().clamp(1, 1000);
    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: top,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (_) => FlLine(
              color: t.colorScheme.outlineVariant.withValues(alpha: 0.5),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                interval: interval,
                getTitlesWidget: (v, meta) => v == meta.max
                    ? const SizedBox.shrink()
                    : Text(_axis(v, currency), style: t.textTheme.labelSmall),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= b.length || i % step != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _short(b[i], report.granularity),
                      style: t.textTheme.labelSmall,
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, _, rod, _) {
                final x = b[group.x];
                final lines = StringBuffer(
                  '${_bucketLabel(x, report.granularity)}\n'
                  'Total ${Money(x.netMinor, currency).format()}',
                );
                if (x.investmentMinor != 0) {
                  lines.write(
                    '\nSavings ${Money(x.savingsMinor, currency).format()}'
                    '\nInvested ${Money(x.investmentMinor, currency).format()}',
                  );
                }
                return BarTooltipItem(
                  lines.toString(),
                  TextStyle(
                    color: t.colorScheme.onInverseSurface,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < b.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: math.max(0, b[i].netMinor).toDouble(),
                    width: b.length > 40 ? 4 : (b.length > 20 ? 8 : 14),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                    rodStackItems: [
                      BarChartRodStackItem(
                        0,
                        math.max(0, b[i].savingsMinor).toDouble(),
                        AppColors.primary,
                      ),
                      BarChartRodStackItem(
                        math.max(0, b[i].savingsMinor).toDouble(),
                        math.max(0, b[i].netMinor).toDouble(),
                        AppColors.accent,
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
        duration: _anim,
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

/// Cumulative saved (solid) against the planned amount (dashed).
class ProgressLineChart extends StatelessWidget {
  const ProgressLineChart({
    super.key,
    required this.report,
    required this.currency,
  });
  final AnalyticsReport report;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = report.progress;
    var maxY = 0;
    for (final x in p) {
      maxY = math.max(maxY, math.max(x.actualMinor, x.expectedMinor ?? 0));
    }
    final (top, interval) = _niceScale(maxY);
    List<FlSpot> spots(int? Function(ProgressPoint) f) => [
      for (var i = 0; i < p.length; i++)
        if (f(p[i]) != null) FlSpot(i.toDouble(), f(p[i])!.toDouble()),
    ];
    final step = (p.length / 6).ceil().clamp(1, 1000);
    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: top,
          minX: 0,
          maxX: math.max(1, p.length - 1).toDouble(),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (_) => FlLine(
              color: t.colorScheme.outlineVariant.withValues(alpha: 0.5),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                interval: interval,
                getTitlesWidget: (v, meta) => v == meta.max
                    ? const SizedBox.shrink()
                    : Text(_axis(v, currency), style: t.textTheme.labelSmall),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: step.toDouble(),
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= p.length || v != i.toDouble()) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      DateFormat('d MMM').format(p[i].date),
                      style: t.textTheme.labelSmall,
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (items) => [
                for (final s in items)
                  LineTooltipItem(
                    '${s.barIndex == 0 ? 'Saved' : 'Planned'} '
                    '${Money(s.y.round(), currency).format()}'
                    '${s.barIndex == 0 ? '\n${DateFormat('d MMM yyyy').format(p[s.x.toInt()].date)}' : ''}',
                    TextStyle(
                      color: t.colorScheme.onInverseSurface,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots((x) => x.actualMinor),
              isCurved: false,
              color: AppColors.primary,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: AppColors.primary.withValues(alpha: 0.12),
              ),
            ),
            if (report.hasExpected)
              LineChartBarData(
                spots: spots((x) => x.expectedMinor),
                color: t.colorScheme.onSurfaceVariant,
                barWidth: 2,
                dashArray: [6, 5],
                dotData: const FlDotData(show: false),
              ),
          ],
        ),
        duration: _anim,
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

/// Donut with a legend. [slices] are (label, minor amount, colour).
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.slices, required this.currency});
  final List<(String, int, Color)> slices;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final total = slices.fold<int>(0, (s, e) => s + e.$2);
    return Row(
      children: [
        SizedBox(
          width: 110,
          height: 110,
          child: PieChart(
            PieChartData(
              centerSpaceRadius: 30,
              sectionsSpace: 2,
              sections: [
                for (final s in slices)
                  PieChartSectionData(
                    value: s.$2.toDouble(),
                    color: s.$3,
                    radius: 20,
                    showTitle: false,
                  ),
              ],
            ),
            duration: _anim,
            curve: Curves.easeOutCubic,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in slices)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: s.$3,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodyMedium,
                            ),
                            Text(
                              '${(s.$2 * 100 / total).toStringAsFixed(0)}% • '
                              '${Money(s.$2, currency).format(compact: true)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodySmall?.copyWith(
                                color: t.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
