import 'package:equatable/equatable.dart';

import '../../core/utils/calendar.dart';
import '../entities/enums.dart';
import '../strategies/strategy.dart';

/// A window in which one qualifying contribution is expected. An exact-date
/// slot has `start == end`; a period slot (week, month) spans several days.
class Slot extends Equatable {
  const Slot(this.start, this.end);
  final DateTime start;
  final DateTime end;

  bool contains(DateTime d) => !d.isBefore(start) && !d.isAfter(end);

  @override
  List<Object?> get props => [start, end];
}

class DateRange extends Equatable {
  const DateRange(this.from, this.to);
  final DateTime from;
  final DateTime to;
  bool contains(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
  @override
  List<Object?> get props => [from, to];
}

abstract final class SlotBuilder {
  /// One exact-date slot per distinct due date of a scheduled plan.
  static List<Slot> fromPlan(StrategyPlan plan) {
    final dates = <DateTime>{
      for (final i in plan.items)
        if (i.dueDate != null) dateOnly(i.dueDate!),
    }.toList()..sort();
    return [for (final d in dates) Slot(d, d)];
  }

  /// Calendar periods for plans without dates (number boards): each day,
  /// ISO week (Mon-Sun) or calendar month overlapping `[from, to]`.
  static List<Slot> periods(Frequency frequency, DateTime from, DateTime to) {
    final start = dateOnly(from), end = dateOnly(to);
    if (end.isBefore(start)) return const [];
    final out = <Slot>[];
    switch (frequency) {
      case Frequency.daily:
        for (final d in eachDay(start, end)) {
          out.add(Slot(d, d));
        }
      case Frequency.weekly || Frequency.custom:
        var ws = weekStart(start);
        while (!ws.isAfter(end)) {
          final we = addDays(ws, 6);
          out.add(
            Slot(ws.isBefore(start) ? start : ws, we.isAfter(end) ? end : we),
          );
          ws = addDays(ws, 7);
        }
      case Frequency.monthly:
        var y = start.year, m = start.month;
        while (!DateTime(y, m, 1).isAfter(end)) {
          final ms = DateTime(y, m, 1), me = DateTime(y, m, daysInMonth(y, m));
          out.add(
            Slot(ms.isBefore(start) ? start : ms, me.isAfter(end) ? end : me),
          );
          m++;
          if (m > 12) {
            m = 1;
            y++;
          }
        }
    }
    return out;
  }
}
