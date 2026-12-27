import '../../core/money/money.dart';
import '../../core/utils/calendar.dart';
import '../engines/goal_prediction.dart';
import '../engines/ledger_stats.dart';
import '../engines/streak_engine.dart';
import '../entities/challenge.dart';
import '../entities/enums.dart';
import '../entities/ledger_entry.dart';
import '../repositories/challenge_repository.dart';
import '../repositories/ledger_repository.dart';
import '../services/challenge_planner.dart';
import '../services/pause_history.dart';
import '../strategies/strategy.dart';

/// Everything the UI needs to show one challenge. Computed, never stored.
class ChallengeOverview {
  const ChallengeOverview({
    required this.challenge,
    required this.saved,
    required this.streak,
    required this.prediction,
    required this.stats,
    required this.todayTarget,
    required this.todayDone,
    required this.nextDue,
    required this.nextDueAmount,
    required this.entries,
  });

  final Challenge challenge;
  final Money saved;
  final StreakResult streak;
  final GoalPrediction prediction;
  final LedgerStats stats;
  final Money todayTarget;
  final Money todayDone;
  final DateTime? nextDue;
  final Money? nextDueAmount;
  final List<LedgerEntry> entries;

  Money get remaining => challenge.target - saved;
  double get percent =>
      saved.percentOf(challenge.target).clamp(0, 100).toDouble();
  bool get isActive => challenge.status == ChallengeStatus.active;
}

class OverviewUseCase {
  const OverviewUseCase({
    required this.challenges,
    required this.ledger,
    required this.planner,
    this.streakEngine = const StreakEngine(),
    this.predictionEngine = const GoalPredictionEngine(),
  });

  final ChallengeRepository challenges;
  final LedgerRepository ledger;
  final ChallengePlanner planner;
  final StreakEngine streakEngine;
  final GoalPredictionEngine predictionEngine;

  Future<List<ChallengeOverview>> loadAll(DateTime now) async {
    final list = await challenges.watchAll().first;
    return [for (final c in list) await forChallenge(c, now)];
  }

  Future<ChallengeOverview?> load(String id, DateTime now) async {
    final c = await challenges.getById(id);
    return c == null || c.isDeleted ? null : forChallenge(c, now);
  }

  Future<ChallengeOverview> forChallenge(Challenge c, DateTime now) async {
    final today = dateOnly(now);
    final entries = await ledger.forChallenge(c.id);
    final saved = Money(
      entries.fold<int>(0, (s, e) => s + e.amount.minor),
      c.currency,
    );
    final plan = planner.planFor(c);
    final net = netByDay(entries);
    final doneDays = contributionDays(entries);

    final streak = streakEngine.compute(
      slots: planner.slotsFor(c, today, plan: plan),
      contributionDates: doneDays,
      today: today,
      pausedRanges: PauseHistory.ranges(c.config, today),
    );
    final prediction = predictionEngine.predict(
      target: c.target,
      saved: saved,
      today: today,
      startDate: c.startDate,
      scheduledPlan: plan,
      recentNetByDay: [for (final e in net.entries) (e.key, e.value)],
    );

    var todayTarget = Money.zero(c.currency);
    PlanItem? next;
    if (plan != null && !plan.isBoard) {
      for (final i in plan.items) {
        final d = dateOnly(i.dueDate!);
        if (d == today) todayTarget += i.amount;
        if (next == null && !d.isBefore(today) && !doneDays.contains(d)) {
          next = i;
        }
      }
    }
    return ChallengeOverview(
      challenge: c,
      saved: saved,
      streak: streak,
      prediction: prediction,
      stats: LedgerStats.compute(entries, today, c.currency),
      todayTarget: todayTarget,
      todayDone: Money(net[today] ?? 0, c.currency),
      nextDue: next == null ? null : dateOnly(next.dueDate!),
      nextDueAmount: next?.amount,
      entries: entries,
    );
  }
}
