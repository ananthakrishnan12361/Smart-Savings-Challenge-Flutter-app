import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/data/repositories/settings_repository_impl.dart';
import 'package:smart_savings_challenge/domain/engines/goal_prediction.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/entities/failures.dart';
import 'package:smart_savings_challenge/domain/services/challenge_planner.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy_registry.dart';
import 'package:smart_savings_challenge/domain/usecases/challenge_service.dart';
import 'package:smart_savings_challenge/domain/usecases/overview_usecase.dart';
import 'package:smart_savings_challenge/domain/usecases/savings_service.dart';

import '../data/test_helpers.dart';

void main() {
  late Fixture f;
  late DateTime now;
  late ChallengeService challenges;
  late SavingsService savings;
  late OverviewUseCase overviews;

  setUp(() {
    f = Fixture();
    now = DateTime(2026, 3, 2, 10); // Monday
    final registry = StrategyRegistry.defaults();
    overviews = OverviewUseCase(
      challenges: f.challenges,
      ledger: f.ledger,
      planner: ChallengePlanner(registry),
    );
    challenges = ChallengeService(
      challenges: f.challenges,
      boards: f.boards,
      registry: registry,
      runInTransaction: <T>(Future<T> Function() a) => f.db.transaction(a),
      clock: () => now,
    );
    savings = SavingsService(
      ledger: f.ledger,
      challenges: f.challenges,
      overviews: overviews,
      clock: () => now,
    );
  });
  tearDown(() => f.close());

  NewChallengeInput boardInput({
    int target = 100000,
    Frequency freq = Frequency.daily,
  }) => NewChallengeInput(
    title: 'Annual board',
    currency: Currency.inr,
    strategyType: StrategyType.numberBoard,
    params: {'minMinor': 2000, 'incrementMinor': 2000, 'maxMinor': 200000},
    startDate: DateTime(2026, 3, 1),
    target: Money.major(target),
    frequency: freq,
  );

  test(
    'creating a 1,00,000 board stores boxes that sum exactly to the target',
    () async {
      final c = await challenges.create(boardInput());
      final board = (await f.boards.boardForChallenge(c.id))!;
      final progress = await f.boards.watchProgress(board.id).first;
      expect(progress.total, Money.major(100000));
      expect(progress.totalBoxes, 100);
      expect(c.target, Money.major(100000));
    },
  );

  test('invalid config is rejected and nothing is saved', () async {
    expect(
      () => challenges.create(
        NewChallengeInput(
          title: 'x',
          currency: Currency.inr,
          strategyType: StrategyType.numberBoard,
          params: const {},
          startDate: now,
          target: Money.major(10),
        ),
      ),
      throwsA(isA<StrategyConfigException>()),
    );
    expect(
      () => challenges.create(
        NewChallengeInput(
          title: ' ',
          currency: Currency.inr,
          strategyType: StrategyType.weekly,
          params: const {},
          startDate: now,
        ),
      ),
      throwsA(isA<InvalidEntryFailure>()),
    );
    expect(await f.challenges.watchAll().first, isEmpty);
  });

  test(
    'scheduled challenge derives target and end date from the plan',
    () async {
      final c = await challenges.create(
        NewChallengeInput(
          title: 'Mondays',
          currency: Currency.inr,
          strategyType: StrategyType.weekly,
          params: {
            'weekdays': [1],
            'amountMinor': 50000,
          },
          startDate: DateTime(2026, 3, 2),
          endDate: DateTime(2026, 3, 30),
        ),
      );
      expect(c.target, Money.major(2500)); // 5 Mondays
      expect(c.endDate, DateTime(2026, 3, 30));
      expect(c.frequency, Frequency.weekly);
    },
  );

  test('confirming a box updates saved amount, streak and overview; duplicate is blocked', () async {
    final c = await challenges.create(boardInput());
    final board = (await f.boards.boardForChallenge(c.id))!;
    final items = await f.boards.watchItems(board.id).first;

    final out = await savings.completeBoxes(
      challengeId: c.id,
      boxIds: [items[2].id],
      on: now,
    );
    expect(out.entries.single.amount, Money.major(60));
    expect(out.challengeCompleted, isFalse);

    final o = (await overviews.load(c.id, now))!;
    expect(o.saved, Money.major(60));
    expect(o.percent, closeTo(0.06, 1e-9));
    expect(o.streak.currentStreak, 1);
    expect(o.todayDone, Money.major(60));

    expect(
      () => savings.completeBoxes(
        challengeId: c.id,
        boxIds: [items[2].id],
        on: now,
      ),
      throwsA(isA<DuplicateCompletionFailure>()),
    );
  });

  test('streak milestone is reported exactly when crossed', () async {
    final c = await challenges.create(boardInput());
    RecordOutcome? last;
    for (var day = 0; day < 3; day++) {
      now = DateTime(2026, 3, 2 + day, 9);
      last = await savings.confirm(
        challengeId: c.id,
        amount: Money.major(10),
        on: now,
      );
    }
    expect(last!.newStreakMilestone, 3);
  });

  test('challenge completes at the target and reopens when a reversal drops it below', () async {
    final c = await challenges.create(
      NewChallengeInput(
        title: 'Small',
        currency: Currency.inr,
        strategyType: StrategyType.numberBoard,
        params: {'algorithm': 'equalSplit', 'boxCount': 2},
        startDate: DateTime(2026, 3, 1),
        target: Money.major(100),
      ),
    );
    final board = (await f.boards.boardForChallenge(c.id))!;
    final items = await f.boards.watchItems(board.id).first;
    final out = await savings.completeBoxes(
      challengeId: c.id,
      boxIds: items.map((i) => i.id).toList(),
      on: now,
    );
    expect(out.challengeCompleted, isTrue);
    expect(
      (await f.challenges.getById(c.id))!.status,
      ChallengeStatus.completed,
    );

    await savings.reverse(out.entries.first);
    expect((await f.challenges.getById(c.id))!.status, ChallengeStatus.active);
  });

  test('pausing excludes the paused days from missed contributions', () async {
    final c = await challenges.create(boardInput());
    now = DateTime(2026, 3, 3);
    await challenges.pause(c.id);
    now = DateTime(2026, 3, 8);
    await challenges.resume(c.id);
    now = DateTime(2026, 3, 9, 8);
    final o = (await overviews.load(c.id, now))!;
    // Daily slots Mar 1,2 (missed) + Mar 3..7 paused + Mar 8 (resume day, missed).
    expect(o.streak.missedSlots.map((s) => s.start.day), [1, 2, 8]);
  });

  test(
    'keeping history on delete leaves totals; full delete removes everything',
    () async {
      final a = await challenges.create(boardInput());
      await savings.confirm(challengeId: a.id, amount: Money.major(5), on: now);
      await challenges.delete(a.id, keepHistory: true);
      expect(await overviews.loadAll(now), isEmpty);
      expect(await f.challenges.savedAmount(a.id), Money.major(5));
      final b = await challenges.create(boardInput());
      await challenges.delete(b.id, keepHistory: false);
      expect(await f.challenges.getById(b.id), isNull);
    },
  );

  test('prediction: on track uses the schedule, behind falls back to pace and says so', () async {
    final c = await challenges.create(
      NewChallengeInput(
        title: 'Daily',
        currency: Currency.inr,
        strategyType: StrategyType.fixedDaily,
        params: {'amountMinor': 10000},
        startDate: DateTime(2026, 3, 1),
        endDate: DateTime(2026, 3, 31),
      ),
    );
    await savings.confirm(
      challengeId: c.id,
      amount: Money.major(100),
      on: DateTime(2026, 3, 1),
    );
    var o = (await overviews.load(
      c.id,
      now,
    ))!; // today = Mar 2, planned 200, saved 100
    expect(o.prediction.isBehind, isTrue);
    expect(o.prediction.basis, PredictionBasis.pace);
    expect(o.todayTarget, Money.major(100));

    await savings.confirm(
      challengeId: c.id,
      amount: Money.major(100),
      on: DateTime(2026, 3, 2),
    );
    o = (await overviews.load(c.id, now))!; // planned 200, saved 200
    expect(o.prediction.isBehind, isFalse);
    expect(o.prediction.basis, PredictionBasis.schedule);
    expect(o.prediction.estimatedDate, DateTime(2026, 3, 31));
  });

  group('board credit, cap and withdrawals', () {
    Future<List<dynamic>> items(String challengeId) async {
      final b = (await f.boards.boardForChallenge(challengeId))!;
      return f.boards.watchItems(b.id).first;
    }

    Future<void> useSmallestFirst() async {
      final settings = DriftSettingsRepository(f.db);
      await settings.set(boardFillOrderKey, BoardFillOrder.smallestFirst.name);
      savings = SavingsService(
        ledger: f.ledger,
        challenges: f.challenges,
        overviews: overviews,
        settings: settings,
        clock: () => now,
      );
    }

    test(
      'free amount fills boxes in order and keeps leftover as credit',
      () async {
        await useSmallestFirst();
        final c = await challenges.create(boardInput());
        final before = await items(c.id);
        final a = before[0].amount; // first box
        final b = before[1].amount;
        final extra = Money(1, Currency.inr);
        final out = await savings.confirm(
          challengeId: c.id,
          amount: a + b + extra,
          on: now,
        );
        expect(out.fill!.filled.length, 2);
        expect(out.fill!.credit, extra);
        expect(out.fill!.next, isNotNull);
        final after = await items(c.id);
        expect(after[0].isCompleted && after[1].isCompleted, isTrue);
        expect(after[2].isCompleted, isFalse);
        // Reversing the entry reopens the boxes again.
        await savings.reverse(out.entries.single);
        final reopened = await items(c.id);
        expect(reopened.where((i) => i.isCompleted), isEmpty);
      },
    );

    test('by default a big deposit fills the big boxes and keeps leftover progress', () async {
      final c = await challenges.create(boardInput(target: 1000));
      final amounts = [for (final i in await items(c.id)) i.amount.minor as int]
        ..sort();
      final out = await savings.confirm(
        challengeId: c.id,
        amount: Money(amounts.last + 1, Currency.inr),
        on: now,
      );
      expect(out.fill!.filled.single.amount.minor, amounts.last);
      expect(out.fill!.credit.minor, 1);
    });

    test('biggest-first order fills the largest boxes first', () async {
      final c = await challenges.create(boardInput(target: 1000));
      final all = await items(c.id);
      final amounts = [for (final i in all) i.amount.minor as int]..sort();
      final biggest = amounts.last;
      final out = await f.ledger.confirmContribution(
        challengeId: c.id,
        amount: Money(biggest, Currency.inr),
        occurredOn: now,
      );
      final fill = await f.ledger.rebalanceBoard(
        c.id,
        order: BoardFillOrder.biggestFirst,
      );
      expect(out.amount.minor, biggest);
      expect(fill.filled.single.amount.minor, biggest);
      expect(fill.credit.minor, 0);
    });

    test('amount below the first box shows credit but fills nothing', () async {
      await useSmallestFirst();
      final c = await challenges.create(boardInput());
      final first = (await items(c.id))[0].amount;
      final out = await savings.confirm(
        challengeId: c.id,
        amount: Money(first.minor - 1, Currency.inr),
        on: now,
      );
      expect(out.fill!.filled, isEmpty);
      expect(out.fill!.credit.minor, first.minor - 1);
      expect(out.fill!.next!.amount, first);
    });

    test('cannot add more than the pending amount', () async {
      final c = await challenges.create(boardInput(target: 1000));
      expect(
        () => savings.confirm(
          challengeId: c.id,
          amount: Money.major(1001),
          on: now,
        ),
        throwsA(isA<InvalidEntryFailure>()),
      );
      await savings.confirm(
        challengeId: c.id,
        amount: Money.major(1000),
        on: now,
      );
      expect(
        () =>
            savings.confirm(challengeId: c.id, amount: Money.major(1), on: now),
        throwsA(isA<InvalidEntryFailure>()),
      );
    });

    test(
      'withdrawal reopens boxes and reactivates a completed challenge',
      () async {
        final c = await challenges.create(boardInput(target: 1000));
        await savings.confirm(
          challengeId: c.id,
          amount: Money.major(1000),
          on: now,
        );
        expect(
          (await f.challenges.getById(c.id))!.status,
          ChallengeStatus.completed,
        );
        await savings.withdraw(
          challengeId: c.id,
          amount: Money.major(1000),
          on: now,
        );
        expect(await f.challenges.savedAmount(c.id), Money.zero(Currency.inr));
        expect(
          (await f.challenges.getById(c.id))!.status,
          ChallengeStatus.active,
        );
        expect((await items(c.id)).where((i) => i.isCompleted), isEmpty);
        // Starting again works.
        final out = await savings.confirm(
          challengeId: c.id,
          amount: Money.major(100),
          on: now,
        );
        expect(out.fill, isNotNull);
        expect(
          () => savings.withdraw(
            challengeId: c.id,
            amount: Money.major(5000),
            on: now,
          ),
          throwsA(isA<InvalidEntryFailure>()),
        );
      },
    );
  });
}
