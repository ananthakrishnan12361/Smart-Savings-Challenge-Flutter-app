import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/data/repositories/achievement_repository_impl.dart';
import 'package:smart_savings_challenge/domain/engines/achievement_engine.dart';
import 'package:smart_savings_challenge/domain/entities/achievement.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/services/challenge_planner.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy_registry.dart';
import 'package:smart_savings_challenge/domain/usecases/achievement_service.dart';
import 'package:smart_savings_challenge/domain/usecases/challenge_service.dart';
import 'package:smart_savings_challenge/domain/usecases/overview_usecase.dart';
import 'package:smart_savings_challenge/domain/usecases/savings_service.dart';

import '../data/test_helpers.dart';

void main() {
  const engine = AchievementEngine();
  final now = DateTime(2026, 3, 10);

  AchievementStatus status(List<AchievementStatus> l, String key) =>
      l.firstWhere((s) => s.def.key == key);

  group('AchievementEngine', () {
    test('nothing unlocks on empty stats; progress is zero', () {
      final r = engine.evaluate(const AchievementStats(), {}, now);
      expect(r.where((s) => s.unlocked), isEmpty);
      expect(r.every((s) => s.progress == 0), isTrue);
    });

    test('threshold unlocks, partial progress is capped and fractional', () {
      final r = engine.evaluate(
        const AchievementStats(contributions: 12, bestStreak: 4),
        {},
        now,
      );
      expect(status(r, 'first_step').unlocked, isTrue);
      expect(status(r, 'contributions_10').unlocked, isTrue);
      expect(status(r, 'contributions_50').unlocked, isFalse);
      expect(status(r, 'contributions_50').progress, 12);
      expect(status(r, 'contributions_50').fraction, closeTo(0.24, 1e-9));
      expect(status(r, 'streak_3').unlocked, isTrue);
      expect(status(r, 'streak_7').progress, 4);
    });

    test('an unlocked badge stays unlocked when the metric later drops', () {
      final earlier = DateTime(2026, 2, 1);
      final r = engine.evaluate(const AchievementStats(), {
        'streak_7': earlier,
      }, now);
      final s = status(r, 'streak_7');
      expect(s.unlocked, isTrue);
      expect(s.unlockedAt, earlier);
      expect(s.fraction, 1);
    });

    test(
      'catalogue keys are unique and every streak milestone has a badge',
      () {
        final keys = AchievementCatalog.all.map((d) => d.key).toList();
        expect(keys.toSet().length, keys.length);
        for (final m in [3, 7, 14, 30, 50, 100, 365]) {
          expect(keys, contains('streak_$m'));
        }
      },
    );
  });

  group('AchievementService', () {
    late Fixture f;
    late DateTime clockNow;
    late ChallengeService challenges;
    late SavingsService savings;
    late AchievementService service;
    late DriftAchievementRepository repo;

    setUp(() {
      f = Fixture();
      clockNow = DateTime(2026, 3, 2, 10);
      final registry = StrategyRegistry.defaults();
      final overviews = OverviewUseCase(
        challenges: f.challenges,
        ledger: f.ledger,
        planner: ChallengePlanner(registry),
      );
      challenges = ChallengeService(
        challenges: f.challenges,
        boards: f.boards,
        registry: registry,
        runInTransaction: <T>(Future<T> Function() a) => f.db.transaction(a),
        clock: () => clockNow,
      );
      savings = SavingsService(
        ledger: f.ledger,
        challenges: f.challenges,
        overviews: overviews,
        clock: () => clockNow,
      );
      repo = DriftAchievementRepository(f.db);
      service = AchievementService(
        overviews: overviews,
        repository: repo,
        clock: () => clockNow,
      );
    });
    tearDown(() => f.close());

    Future<String> daily({
      EntryKind kind = EntryKind.savings,
      DateTime? end,
    }) async => (await challenges.create(
      NewChallengeInput(
        title: 'Daily',
        currency: Currency.inr,
        strategyType: StrategyType.fixedDaily,
        params: {'amountMinor': 10000},
        startDate: DateTime(2026, 3, 1),
        endDate: end ?? DateTime(2026, 3, 31),
        category: kind,
      ),
    )).id;

    test('first contribution unlocks First step exactly once', () async {
      final id = await daily();
      expect(await service.sync(), isEmpty);
      await savings.confirm(
        challengeId: id,
        amount: Money.major(100),
        on: DateTime(2026, 3, 2),
      );
      final first = await service.sync();
      expect(first.map((d) => d.key), contains('first_step'));
      expect(await service.sync(), isEmpty, reason: 'already unlocked');
      expect((await repo.unlocked()).keys, contains('first_step'));
    });

    test('reversed contributions do not count; unlocks are kept', () async {
      final id = await daily();
      final out = await savings.confirm(
        challengeId: id,
        amount: Money.major(100),
        on: DateTime(2026, 3, 2),
      );
      var stats = AchievementService.statsFrom(
        await OverviewUseCase(
          challenges: f.challenges,
          ledger: f.ledger,
          planner: ChallengePlanner(StrategyRegistry.defaults()),
        ).loadAll(clockNow),
      );
      expect(stats.contributions, 1);
      await service.sync();
      await savings.reverse(out.entries.single);
      stats = AchievementService.statsFrom(
        await OverviewUseCase(
          challenges: f.challenges,
          ledger: f.ledger,
          planner: ChallengePlanner(StrategyRegistry.defaults()),
        ).loadAll(clockNow),
      );
      expect(stats.contributions, 0);
      final s = await service.statuses();
      expect(status(s, 'first_step').unlocked, isTrue);
    });

    test('investment, completion and halfway badges', () async {
      final id = await daily(
        kind: EntryKind.investment,
        end: DateTime(2026, 3, 2),
      );
      await savings.confirm(
        challengeId: id,
        amount: Money.major(100),
        on: DateTime(2026, 3, 2),
        kind: EntryKind.investment,
      );
      final keys = (await service.sync()).map((d) => d.key);
      expect(keys, containsAll(['investor', 'halfway', 'first_step']));
      expect(keys, isNot(contains('goal_1')));
      await savings.confirm(
        challengeId: id,
        amount: Money.major(100),
        on: DateTime(2026, 3, 2),
      );
      expect((await service.sync()).map((d) => d.key), contains('goal_1'));
    });
  });
}
