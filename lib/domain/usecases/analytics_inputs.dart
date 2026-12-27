import '../../core/utils/calendar.dart';
import '../engines/analytics_engine.dart';
import '../services/challenge_planner.dart';
import 'overview_usecase.dart';

/// Turns a challenge overview into analytics input: its entries plus the
/// planned amount per day (the "target" line).
///
/// * Scheduled strategies: the plan's own due dates and amounts.
/// * Boards with an end date: the target spread evenly over the days (a
///   neutral pace line, since boxes can be picked in any order).
/// * Boards without an end date: no plan line.
AnalyticsChallenge analyticsChallengeFor(
  ChallengeOverview o,
  ChallengePlanner planner,
) {
  final c = o.challenge;
  final schedule = <(DateTime, int)>[];
  final plan = planner.planFor(c);
  if (plan != null && !plan.isBoard) {
    for (final i in plan.items) {
      if (i.dueDate != null) {
        schedule.add((dateOnly(i.dueDate!), i.amount.minor));
      }
    }
  } else if (c.endDate != null) {
    final start = dateOnly(c.startDate), end = dateOnly(c.endDate!);
    final n = daysBetween(start, end) + 1;
    if (n > 0) {
      var prev = 0;
      for (var i = 0; i < n; i++) {
        final cum = c.target.minor * (i + 1) ~/ n;
        schedule.add((addDays(start, i), cum - prev));
        prev = cum;
      }
    }
  }
  return AnalyticsChallenge(
    id: c.id,
    title: c.title,
    strategyType: c.strategyType,
    entries: o.entries,
    schedule: schedule,
  );
}
