import 'package:equatable/equatable.dart';

import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import '../../core/utils/calendar.dart';
import '../strategies/strategy.dart';

enum PredictionBasis { completed, schedule, pace, none }

class GoalPrediction extends Equatable {
  const GoalPrediction({
    required this.basis,
    this.estimatedDate,
    this.behindBy,
  });
  final PredictionBasis basis;
  final DateTime? estimatedDate;

  /// Scheduled plans only: how much less than planned has been saved so far.
  final Money? behindBy;

  bool get isBehind => behindBy != null && behindBy!.minor > 0;

  @override
  List<Object?> get props => [basis, estimatedDate, behindBy];
}

/// Estimates when a goal will be reached from the current contribution schedule
/// (or from recent pace for boards). Deterministic and offline.
class GoalPredictionEngine {
  const GoalPredictionEngine({this.paceWindowDays = 30});
  final int paceWindowDays;

  GoalPrediction predict({
    required Money target,
    required Money saved,
    required DateTime today,
    required DateTime startDate,
    StrategyPlan? scheduledPlan,
    Iterable<(DateTime, int)> recentNetByDay = const [],
  }) {
    final t = dateOnly(today);
    final remaining = target.minor - saved.minor;
    if (target.minor > 0 && remaining <= 0) {
      return const GoalPrediction(basis: PredictionBasis.completed);
    }

    if (scheduledPlan != null && !scheduledPlan.isBoard) {
      final planned = scheduledPlan.plannedUntil(t);
      final behind = Money(planned.minor - saved.minor, target.currency);
      var cumulative = saved.minor;
      for (final i in scheduledPlan.items.where((i) => i.dueDate!.isAfter(t))) {
        cumulative += i.amount.minor;
        if (cumulative >= target.minor) {
          return GoalPrediction(
            basis: PredictionBasis.schedule,
            estimatedDate: i.dueDate,
            behindBy: behind,
          );
        }
      }
      // The remaining plan cannot reach the target: fall through to pace.
      final fromPace = _pace(
        remaining,
        t,
        startDate,
        recentNetByDay,
        target.currency,
      );
      return GoalPrediction(
        basis: fromPace.basis,
        estimatedDate: fromPace.estimatedDate,
        behindBy: behind,
      );
    }
    return _pace(remaining, t, startDate, recentNetByDay, target.currency);
  }

  GoalPrediction _pace(
    int remaining,
    DateTime t,
    DateTime start,
    Iterable<(DateTime, int)> net,
    Currency c,
  ) {
    final from = addDays(t, -(paceWindowDays - 1));
    final windowStart = start.isAfter(from) ? dateOnly(start) : from;
    final days = daysBetween(windowStart, t) + 1;
    final sum = net
        .where((e) => !e.$1.isBefore(windowStart) && !e.$1.isAfter(t))
        .fold<int>(0, (a, e) => a + e.$2);
    if (sum <= 0 || days <= 0) {
      return const GoalPrediction(basis: PredictionBasis.none);
    }
    final perDay = sum / days;
    final daysLeft = (remaining / perDay).ceil();
    return GoalPrediction(
      basis: PredictionBasis.pace,
      estimatedDate: addDays(t, daysLeft),
    );
  }
}
