import 'package:equatable/equatable.dart';

import '../../core/utils/calendar.dart';
import '../entities/enums.dart';
import '../entities/ledger_entry.dart';

enum Granularity { day, week, month }

/// One challenge as the analytics engine sees it (single currency, minor units).
class AnalyticsChallenge extends Equatable {
  const AnalyticsChallenge({
    required this.id,
    required this.title,
    required this.strategyType,
    required this.entries,
    this.schedule = const [],
  });

  final String id;
  final String title;
  final StrategyType strategyType;
  final List<LedgerEntry> entries;

  /// Planned amount per due date (minor units); drives the "target" line.
  final List<(DateTime, int)> schedule;

  @override
  List<Object?> get props => [id, title, strategyType, entries, schedule];
}

class AnalyticsBucket extends Equatable {
  const AnalyticsBucket({
    required this.start,
    required this.end,
    required this.savingsMinor,
    required this.investmentMinor,
  });
  final DateTime start;
  final DateTime end;
  final int savingsMinor;
  final int investmentMinor;
  int get netMinor => savingsMinor + investmentMinor;
  @override
  List<Object?> get props => [start, end, savingsMinor, investmentMinor];
}

class ProgressPoint extends Equatable {
  const ProgressPoint(this.date, this.actualMinor, this.expectedMinor);
  final DateTime date;
  final int actualMinor;

  /// Null when none of the challenges has a planned schedule.
  final int? expectedMinor;
  @override
  List<Object?> get props => [date, actualMinor, expectedMinor];
}

class AnalyticsReport extends Equatable {
  const AnalyticsReport({
    required this.from,
    required this.to,
    required this.granularity,
    required this.buckets,
    required this.progress,
    required this.byStrategy,
    required this.savingsMinor,
    required this.investmentMinor,
    required this.activeDays,
    required this.bestDayMinor,
  });

  final DateTime from;
  final DateTime to;
  final Granularity granularity;
  final List<AnalyticsBucket> buckets;
  final List<ProgressPoint> progress;

  /// Net amount per strategy inside the range (only strategies with entries).
  final Map<StrategyType, int> byStrategy;
  final int savingsMinor;
  final int investmentMinor;
  final int activeDays;
  final int bestDayMinor;

  int get totalMinor => savingsMinor + investmentMinor;
  int get days => daysBetween(from, to) + 1;
  int get averagePerActiveDayMinor =>
      activeDays == 0 ? 0 : totalMinor ~/ activeDays;
  bool get isEmpty => buckets.every((b) => b.netMinor == 0);
  bool get hasExpected => progress.any((p) => p.expectedMinor != null);

  @override
  List<Object?> get props => [
    from,
    to,
    granularity,
    buckets,
    progress,
    byStrategy,
    savingsMinor,
    investmentMinor,
    activeDays,
    bestDayMinor,
  ];
}

/// Pure analytics over the ledger. Everything is net of reversals, so an
/// undone entry never inflates a chart.
class AnalyticsEngine {
  const AnalyticsEngine();

  static Granularity granularityFor(int days) => days <= 31
      ? Granularity.day
      : days <= 190
      ? Granularity.week
      : Granularity.month;

  AnalyticsReport compute({
    required List<AnalyticsChallenge> challenges,
    required DateTime from,
    required DateTime to,
    required DateTime today,
    Granularity? granularity,
  }) {
    final end = dateOnly(to).isAfter(dateOnly(today))
        ? dateOnly(today)
        : dateOnly(to);
    final start = dateOnly(from).isAfter(end) ? end : dateOnly(from);
    final gran = granularity ?? granularityFor(daysBetween(start, end) + 1);

    final savingsByDay = <DateTime, int>{};
    final investByDay = <DateTime, int>{};
    final strategy = <StrategyType, int>{};
    final actualByDay = <DateTime, int>{};
    final expectedByDay = <DateTime, int>{};
    var anySchedule = false;
    var baseline = 0;
    var expectedBaseline = 0;

    for (final c in challenges) {
      for (final e in c.entries) {
        final d = dateOnly(e.occurredOn);
        if (d.isAfter(end)) continue;
        if (d.isBefore(start)) {
          baseline += e.amount.minor;
          continue;
        }
        actualByDay[d] = (actualByDay[d] ?? 0) + e.amount.minor;
        final map = e.kind == EntryKind.investment ? investByDay : savingsByDay;
        map[d] = (map[d] ?? 0) + e.amount.minor;
        final s = e.strategyType ?? c.strategyType;
        strategy[s] = (strategy[s] ?? 0) + e.amount.minor;
      }
      for (final (due, minor) in c.schedule) {
        anySchedule = true;
        final d = dateOnly(due);
        if (d.isAfter(end)) continue;
        if (d.isBefore(start)) {
          expectedBaseline += minor;
        } else {
          expectedByDay[d] = (expectedByDay[d] ?? 0) + minor;
        }
      }
    }
    strategy.removeWhere((_, v) => v <= 0);

    final progress = <ProgressPoint>[];
    var actual = baseline, expected = expectedBaseline;
    var activeDays = 0, best = 0, savings = 0, invest = 0;
    for (final d in eachDay(start, end)) {
      final net = actualByDay[d] ?? 0;
      actual += net;
      expected += expectedByDay[d] ?? 0;
      savings += savingsByDay[d] ?? 0;
      invest += investByDay[d] ?? 0;
      if (net > 0) activeDays++;
      if (net > best) best = net;
      progress.add(ProgressPoint(d, actual, anySchedule ? expected : null));
    }

    return AnalyticsReport(
      from: start,
      to: end,
      granularity: gran,
      buckets: _buckets(gran, start, end, savingsByDay, investByDay),
      progress: progress,
      byStrategy: strategy,
      savingsMinor: savings,
      investmentMinor: invest,
      activeDays: activeDays,
      bestDayMinor: best,
    );
  }

  List<AnalyticsBucket> _buckets(
    Granularity g,
    DateTime start,
    DateTime end,
    Map<DateTime, int> savings,
    Map<DateTime, int> invest,
  ) {
    final ranges = <(DateTime, DateTime)>[];
    switch (g) {
      case Granularity.day:
        for (final d in eachDay(start, end)) {
          ranges.add((d, d));
        }
      case Granularity.week:
        var ws = weekStart(start);
        while (!ws.isAfter(end)) {
          final we = addDays(ws, 6);
          ranges.add((
            ws.isBefore(start) ? start : ws,
            we.isAfter(end) ? end : we,
          ));
          ws = addDays(ws, 7);
        }
      case Granularity.month:
        var y = start.year, m = start.month;
        while (!DateTime(y, m, 1).isAfter(end)) {
          final ms = DateTime(y, m, 1), me = DateTime(y, m, daysInMonth(y, m));
          ranges.add((
            ms.isBefore(start) ? start : ms,
            me.isAfter(end) ? end : me,
          ));
          m++;
          if (m > 12) {
            m = 1;
            y++;
          }
        }
    }
    return [
      for (final (a, b) in ranges)
        AnalyticsBucket(
          start: a,
          end: b,
          savingsMinor: _sum(savings, a, b),
          investmentMinor: _sum(invest, a, b),
        ),
    ];
  }

  static int _sum(Map<DateTime, int> m, DateTime a, DateTime b) {
    var s = 0;
    for (final d in eachDay(a, b)) {
      s += m[d] ?? 0;
    }
    return s;
  }
}
