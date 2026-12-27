import '../engines/achievement_engine.dart';
import '../entities/achievement.dart';
import '../entities/enums.dart';
import '../entities/ledger_entry.dart';
import '../repositories/achievement_repository.dart';
import 'overview_usecase.dart';
import '../engines/ledger_stats.dart';

/// Unlocks badges from the current data. Idempotent: call after any change.
class AchievementService {
  AchievementService({
    required this.overviews,
    required this.repository,
    required this.clock,
    this.engine = const AchievementEngine(),
  });

  final OverviewUseCase overviews;
  final AchievementRepository repository;
  final DateTime Function() clock;
  final AchievementEngine engine;

  static AchievementStats statsFrom(List<ChallengeOverview> all) {
    var contributions = 0, investments = 0, best = 0, completed = 0, pct = 0;
    final days = <DateTime>{};
    for (final o in all) {
      final reversed = {
        for (final e in o.entries)
          if (e.reversesId != null) e.reversesId!,
      };
      for (final LedgerEntry e in o.entries) {
        final live =
            e.entryType != EntryType.reversal &&
            e.entryType != EntryType.withdrawal &&
            !reversed.contains(e.id);
        if (!live) continue;
        contributions++;
        if (e.kind == EntryKind.investment) investments++;
      }
      days.addAll(contributionDays(o.entries));
      if (o.streak.longestStreak > best) best = o.streak.longestStreak;
      if (o.challenge.status == ChallengeStatus.completed) completed++;
      final p = o.percent.floor();
      if (p > pct) pct = p;
    }
    return AchievementStats(
      contributions: contributions,
      activeDays: days.length,
      bestStreak: best,
      challengesCreated: all.length,
      challengesCompleted: completed,
      bestGoalPercent: pct,
      investments: investments,
    );
  }

  /// Current status of every badge (does not write).
  Future<List<AchievementStatus>> statuses() async {
    final all = await overviews.loadAll(clock());
    return engine.evaluate(
      statsFrom(all),
      await repository.unlocked(),
      clock(),
    );
  }

  /// Stores any newly earned badges and returns them (for celebrating).
  Future<List<AchievementDef>> sync() async {
    final now = clock();
    final before = await repository.unlocked();
    final all = await overviews.loadAll(now);
    final result = engine.evaluate(statsFrom(all), before, now);
    final fresh = [
      for (final s in result)
        if (s.unlocked && !before.containsKey(s.def.key)) s.def,
    ];
    for (final d in fresh) {
      await repository.unlock(d.key, now);
    }
    return fresh;
  }
}
