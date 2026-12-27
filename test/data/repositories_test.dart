import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/database/app_database.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/data/repositories/settings_repository_impl.dart';
import 'package:smart_savings_challenge/domain/entities/challenge.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/entities/failures.dart';
import 'package:smart_savings_challenge/domain/entities/savings_board.dart';

import 'test_helpers.dart';

void main() {
  late Fixture f;
  setUp(() => f = Fixture());
  tearDown(() => f.close());

  group('challenges', () {
    test('create, read, update, status', () async {
      final c = await f.newChallenge();
      expect((await f.challenges.getById(c.id))!.title, 'Annual');

      await f.challenges.update(
        c.copyWith(title: 'Renamed', target: Money.major(5000)),
      );
      final u = (await f.challenges.getById(c.id))!;
      expect(u.title, 'Renamed');
      expect(u.target, Money.major(5000));

      await f.challenges.setStatus(c.id, ChallengeStatus.paused);
      expect(
        (await f.challenges.getById(c.id))!.status,
        ChallengeStatus.paused,
      );
    });

    test('rejects blank title and unknown ids', () async {
      expect(
        () => f.newChallenge(title: '  '),
        throwsA(isA<InvalidEntryFailure>()),
      );
      expect(
        () => f.challenges.setStatus('nope', ChallengeStatus.paused),
        throwsA(isA<NotFoundFailure>()),
      );
    });

    test('config JSON and unknown enum values round-trip safely', () async {
      final c = await f.challenges.create(
        Challenge(
          id: '',
          title: 'Cfg',
          target: Money.major(10),
          startDate: DateTime(2026, 2, 3),
          strategyType: StrategyType.weekly,
          frequency: Frequency.weekly,
          config: const {
            'weekdays': [1, 4],
          },
          createdAt: f.now,
          updatedAt: f.now,
        ),
      );
      expect((await f.challenges.getById(c.id))!.config['weekdays'], [1, 4]);

      // A future app version may write a strategy this build does not know.
      await (f.db.update(f.db.challenges))
          .write(const ChallengesCompanion(strategyType: Value('futureThing')));
      expect(
        (await f.challenges.getById(c.id))!.strategyType,
        StrategyType.custom,
      );
    });

    test(
      'delete keeping history hides challenge but keeps ledger totals',
      () async {
        final c = await f.newChallenge();
        await f.ledger.confirmContribution(
          challengeId: c.id,
          amount: Money.major(500),
          occurredOn: f.now,
        );
        await f.challenges.delete(c.id, keepHistory: true);

        expect(await f.challenges.watchAll().first, isEmpty);
        expect(await f.challenges.savedAmount(c.id), Money.major(500));
        // contributions to a deleted challenge are refused
        expect(
          () => f.ledger.confirmContribution(
            challengeId: c.id,
            amount: Money.major(1),
            occurredOn: f.now,
          ),
          throwsA(isA<NotFoundFailure>()),
        );
      },
    );

    test('permanent delete cascades to ledger, boards and items', () async {
      final c = await f.newChallenge();
      final items = await f.newBoard(c, [100, 200]);
      await f.ledger.completeBoxes(
        challengeId: c.id,
        boardItemIds: [items[0].id],
        occurredOn: f.now,
      );
      await f.challenges.delete(c.id, keepHistory: false);

      expect(await f.db.select(f.db.ledgerEntries).get(), isEmpty);
      expect(await f.db.select(f.db.boards).get(), isEmpty);
      expect(await f.db.select(f.db.boardItems).get(), isEmpty);
    });
  });

  group('ledger', () {
    test('confirmed contributions add up; amount must be positive', () async {
      final c = await f.newChallenge();
      await f.ledger.confirmContribution(
        challengeId: c.id,
        amount: Money.major(100),
        occurredOn: f.now,
      );
      await f.ledger.confirmContribution(
        challengeId: c.id,
        amount: Money.major(250),
        occurredOn: f.now,
        kind: EntryKind.investment,
      );
      expect(await f.challenges.savedAmount(c.id), Money.major(350));
      expect(
        () => f.ledger.confirmContribution(
          challengeId: c.id,
          amount: const Money.zero(),
          occurredOn: f.now,
        ),
        throwsA(isA<InvalidEntryFailure>()),
      );
    });

    test(
      'reversal nets to zero, cannot be repeated, reversal cannot be reversed',
      () async {
        final c = await f.newChallenge();
        final e = await f.ledger.confirmContribution(
          challengeId: c.id,
          amount: Money.major(100),
          occurredOn: f.now,
        );
        final r = await f.ledger.reverse(e.id);
        expect(r.amount, Money.major(-100));
        expect(await f.challenges.savedAmount(c.id), const Money.zero());
        expect(await f.ledger.reversedIds(c.id), {e.id});

        expect(
          () => f.ledger.reverse(e.id),
          throwsA(isA<AlreadyReversedFailure>()),
        );
        expect(
          () => f.ledger.reverse(r.id),
          throwsA(isA<InvalidEntryFailure>()),
        );
      },
    );

    test('correction replaces the amount and keeps an audit trail', () async {
      final c = await f.newChallenge();
      final e = await f.ledger.confirmContribution(
        challengeId: c.id,
        amount: Money.major(1000),
        occurredOn: f.now,
      );
      final fixed = await f.ledger.correct(e.id, newAmount: Money.major(100));
      expect(fixed.entryType, EntryType.correction);
      expect(await f.challenges.savedAmount(c.id), Money.major(100));
      expect(
        (await f.db.select(f.db.ledgerEntries).get()).length,
        3,
      ); // original, reversal, correction
    });

    test('same-day entries are kept as separate rows', () async {
      final c = await f.newChallenge();
      for (var i = 0; i < 3; i++) {
        await f.ledger.confirmContribution(
          challengeId: c.id,
          amount: Money.major(10),
          occurredOn: f.now,
        );
      }
      final rows = await f.ledger.between(
        DateTime(2026, 1, 10),
        DateTime(2026, 1, 10),
      );
      expect(rows.length, 3);
    });

    test('between() filters by inclusive date range', () async {
      final c = await f.newChallenge();
      for (final d in [9, 10, 11, 12]) {
        await f.ledger.confirmContribution(
          challengeId: c.id,
          amount: Money.major(1),
          occurredOn: DateTime(2026, 1, d),
        );
      }
      final r = await f.ledger.between(
        DateTime(2026, 1, 10),
        DateTime(2026, 1, 11),
      );
      expect(r.map((e) => e.occurredOn.day), [10, 11]);
    });
  });

  group('boards', () {
    test('rejects boards whose boxes do not equal the target', () async {
      final c = await f.newChallenge();
      final board = SavingsBoard(
        id: 'b',
        challengeId: c.id,
        title: 't',
        target: Money.major(1000),
        algorithm: 'x',
        createdAt: f.now,
      );
      final items = [
        BoardItem(id: 'i', boardId: 'b', amount: Money.major(999), sequence: 1),
      ];
      expect(
        () => f.boards.createBoard(board, items),
        throwsA(isA<InvalidEntryFailure>()),
      );
    });

    test(
      'completing boxes records one entry each and updates progress',
      () async {
        final c = await f.newChallenge();
        final items = await f.newBoard(c, [20, 40, 60, 80]);
        final entries = await f.ledger.completeBoxes(
          challengeId: c.id,
          boardItemIds: [items[0].id, items[2].id],
          occurredOn: f.now,
        );
        expect(entries.map((e) => e.amount.minor), [
          Money.major(20).minor,
          Money.major(60).minor,
        ]);

        final p = await f.boards.watchProgress('board-${c.id}').first;
        expect(p.completedBoxes, 2);
        expect(p.pendingBoxes, 2);
        expect(p.completed, Money.major(80));
        expect(p.remaining, Money.major(120));
        expect(p.percent, 40);
        expect(await f.challenges.savedAmount(c.id), Money.major(80));
      },
    );

    test('a box cannot be completed twice, even in the same batch', () async {
      final c = await f.newChallenge();
      final items = await f.newBoard(c, [20, 40]);
      await f.ledger.completeBoxes(
        challengeId: c.id,
        boardItemIds: [items[0].id],
        occurredOn: f.now,
      );
      expect(
        () => f.ledger.completeBoxes(
          challengeId: c.id,
          boardItemIds: [items[0].id, items[1].id],
          occurredOn: f.now,
        ),
        throwsA(isA<DuplicateCompletionFailure>()),
      );
      // atomic: the failed batch must not have completed the second box
      final p = await f.boards.watchProgress('board-${c.id}').first;
      expect(p.completedBoxes, 1);
      expect(await f.challenges.savedAmount(c.id), Money.major(20));
    });

    test('reversing a box entry reopens the box so it can be redone', () async {
      final c = await f.newChallenge();
      final items = await f.newBoard(c, [20, 40]);
      final e = (await f.ledger.completeBoxes(
        challengeId: c.id,
        boardItemIds: [items[0].id],
        occurredOn: f.now,
      )).single;
      await f.ledger.reverse(e.id);
      expect(
        (await f.boards.watchProgress('board-${c.id}').first).completedBoxes,
        0,
      );
      await f.ledger.completeBoxes(
        challengeId: c.id,
        boardItemIds: [items[0].id],
        occurredOn: f.now,
      );
      expect(await f.challenges.savedAmount(c.id), Money.major(20));
    });

    test('boxes from another challenge are rejected', () async {
      final a = await f.newChallenge(title: 'A');
      final b = await f.newChallenge(title: 'B');
      final items = await f.newBoard(a, [20]);
      expect(
        () => f.ledger.completeBoxes(
          challengeId: b.id,
          boardItemIds: [items[0].id],
          occurredOn: f.now,
        ),
        throwsA(isA<InvalidEntryFailure>()),
      );
    });
  });

  group('database', () {
    test('foreign keys are enforced', () async {
      expect(
        () => f.db
            .into(f.db.ledgerEntries)
            .insert(
              LedgerEntriesCompanion.insert(
                id: 'x',
                challengeId: 'missing',
                amountMinor: 1,
                currency: 'INR',
                occurredOn: '2026-01-01',
                kind: 'savings',
                entryType: 'contribution',
                createdAt: f.now,
              ),
            ),
        throwsA(anything),
      );
    });

    test('notification dedupe key is unique', () async {
      Future<void> insert(String id) => f.db
          .into(f.db.notificationLogs)
          .insert(
            NotificationLogsCompanion.insert(
              id: id,
              kind: 'missed',
              title: 't',
              body: 'b',
              dedupeKey: 'missed:c1:2026-01-05',
            ),
          );
      await insert('n1');
      expect(() => insert('n2'), throwsA(anything));
    });

    test('settings store arbitrary JSON values', () async {
      final s = DriftSettingsRepository(f.db);
      expect(await s.get<String>('theme'), isNull);
      await s.set('theme', 'dark');
      await s.set('notif', {'enabled': true, 'hour': 20});
      expect(await s.get<String>('theme'), 'dark');
      expect((await s.get<Map<String, dynamic>>('notif'))!['hour'], 20);
      await s.set('theme', 'light');
      expect(await s.get<String>('theme'), 'light');
      await s.remove('theme');
      expect(await s.get<String>('theme'), isNull);
    });

    test('schema version is 1', () => expect(f.db.schemaVersion, 1));
  });
}
