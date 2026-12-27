import 'package:equatable/equatable.dart';

import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import '../../core/utils/calendar.dart';
import '../entities/enums.dart';
import '../entities/ledger_entry.dart';

/// Net totals per calendar date (contributions minus reversals).
Map<DateTime, int> netByDay(Iterable<LedgerEntry> entries) {
  final m = <DateTime, int>{};
  for (final e in entries) {
    final d = dateOnly(e.occurredOn);
    m[d] = (m[d] ?? 0) + e.amount.minor;
  }
  return m;
}

/// Dates with a positive net amount: the only days that count for streaks.
Set<DateTime> contributionDays(Iterable<LedgerEntry> entries) => {
  // Withdrawals never cancel a day you really saved on.
  for (final e in netByDay(
    entries.where((x) => x.entryType != EntryType.withdrawal),
  ).entries)
    if (e.value > 0) e.key,
};

class LedgerStats extends Equatable {
  const LedgerStats({
    required this.total,
    required this.today,
    required this.thisWeek,
    required this.thisMonth,
    required this.averageDaily,
    required this.highest,
    required this.completedCount,
  });

  final Money total;
  final Money today;
  final Money thisWeek;
  final Money thisMonth;
  final Money averageDaily;
  final Money highest;
  final int completedCount;

  static LedgerStats compute(
    Iterable<LedgerEntry> entries,
    DateTime now,
    Currency currency,
  ) {
    final t = dateOnly(now);
    final ws = weekStart(t);
    final reversed = {
      for (final e in entries)
        if (e.reversesId != null) e.reversesId!,
    };
    var total = 0, today = 0, week = 0, month = 0, highest = 0, count = 0;
    DateTime? first;
    for (final e in entries) {
      final d = dateOnly(e.occurredOn);
      total += e.amount.minor;
      if (sameDay(d, t)) today += e.amount.minor;
      if (!d.isBefore(ws) && !d.isAfter(t)) week += e.amount.minor;
      if (d.year == t.year && d.month == t.month) month += e.amount.minor;
      final live =
          e.entryType != EntryType.reversal &&
          e.entryType != EntryType.withdrawal &&
          !reversed.contains(e.id);
      if (live) {
        count++;
        if (e.amount.minor > highest) highest = e.amount.minor;
        if (first == null || d.isBefore(first)) first = d;
      }
    }
    final span = first == null ? 1 : daysBetween(first, t) + 1;
    return LedgerStats(
      total: Money(total, currency),
      today: Money(today, currency),
      thisWeek: Money(week, currency),
      thisMonth: Money(month, currency),
      averageDaily: Money(total ~/ (span < 1 ? 1 : span), currency),
      highest: Money(highest, currency),
      completedCount: count,
    );
  }

  @override
  List<Object?> get props => [
    total,
    today,
    thisWeek,
    thisMonth,
    averageDaily,
    highest,
    completedCount,
  ];
}
