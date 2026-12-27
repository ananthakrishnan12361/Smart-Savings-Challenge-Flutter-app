import '../../core/utils/calendar.dart';
import '../engines/slot.dart';
import '../entities/challenge.dart';
import '../entities/enums.dart';
import '../strategies/strategy.dart';
import '../strategies/strategy_registry.dart';

/// Rebuilds a challenge's plan and streak slots deterministically from its
/// stored config. Nothing about the plan is duplicated in the database.
class ChallengePlanner {
  const ChallengePlanner(this.registry);
  final StrategyRegistry registry;

  Map<String, dynamic> paramsOf(Challenge c) =>
      Map<String, dynamic>.from((c.config['params'] as Map?) ?? const {});

  StrategyRequest requestFor(Challenge c) => StrategyRequest(
    currency: c.currency,
    params: paramsOf(c),
    startDate: c.startDate,
    endDate: c.endDate,
    target: c.target,
  );

  /// Null if the stored params can no longer produce a plan.
  StrategyPlan? planFor(Challenge c) {
    try {
      return registry.forType(c.strategyType).generate(requestFor(c));
    } on StrategyConfigException {
      return null;
    }
  }

  bool isBoard(Challenge c) => c.strategyType == StrategyType.numberBoard;

  /// Streak slots: exact due dates for scheduled strategies, calendar periods
  /// (by the challenge frequency) for boards.
  List<Slot> slotsFor(Challenge c, DateTime today, {StrategyPlan? plan}) {
    if (isBoard(c)) {
      final end = c.endDate != null && c.endDate!.isBefore(today)
          ? c.endDate!
          : today;
      return SlotBuilder.periods(c.frequency, c.startDate, end);
    }
    final p = plan ?? planFor(c);
    return p == null ? const [] : SlotBuilder.fromPlan(p);
  }

  /// First due date on/after [today] without a contribution.
  DateTime? nextDueDate(
    StrategyPlan? plan,
    DateTime today,
    Set<DateTime> doneDays,
  ) {
    if (plan == null || plan.isBoard) return null;
    for (final i in plan.items) {
      final d = dateOnly(i.dueDate!);
      if (!d.isBefore(dateOnly(today)) && !doneDays.contains(d)) return d;
    }
    return null;
  }
}
