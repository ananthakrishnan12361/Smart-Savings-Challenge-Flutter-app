import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/database/app_database.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/core/utils/calendar.dart';
import 'package:smart_savings_challenge/core/utils/date_key.dart';
import 'package:smart_savings_challenge/data/repositories/challenge_repository_impl.dart';
import 'package:smart_savings_challenge/data/repositories/ledger_repository_impl.dart';
import 'package:smart_savings_challenge/domain/engines/slot.dart';
import 'package:smart_savings_challenge/domain/engines/streak_engine.dart';
import 'package:smart_savings_challenge/domain/entities/challenge.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy_registry.dart';

StrategyPlan plan(
  StrategyType t,
  Map<String, dynamic> params,
  DateTime start,
  DateTime end,
) => StrategyRegistry.defaults()
    .forType(t)
    .generate(
      StrategyRequest(
        currency: Currency.inr,
        params: params,
        startDate: start,
        endDate: end,
      ),
    );

void main() {
  group('leap years and month ends', () {
    test(
      'monthly on the 31st clamps to the real last day, including Feb 29',
      () {
        final p = plan(
          StrategyType.monthly,
          {'dayOfMonth': 31, 'amountMinor': 100000},
          DateTime(2027, 12, 1),
          DateTime(2028, 5, 31),
        );
        final days = p.items.map((i) => i.dueDate!).toList();
        expect(days, [
          DateTime(2027, 12, 31),
          DateTime(2028, 1, 31),
          DateTime(2028, 2, 29), // leap year
          DateTime(2028, 3, 31),
          DateTime(2028, 4, 30),
          DateTime(2028, 5, 31),
        ]);
        final common = plan(
          StrategyType.monthly,
          {'dayOfMonth': 30, 'amountMinor': 100000},
          DateTime(2027, 2, 1),
          DateTime(2027, 2, 28),
        );
        expect(common.items.single.dueDate, DateTime(2027, 2, 28));
      },
    );

    test('daily plans include Feb 29 only in leap years', () {
      int count(int y) => plan(
        StrategyType.fixedDaily,
        {'amountMinor': 100},
        DateTime(y, 2, 27),
        DateTime(y, 3, 2),
      ).items.length;
      expect(count(2028), 5);
      expect(count(2027), 4);
      expect(isLeapYear(2100), isFalse);
      expect(isLeapYear(2000), isTrue);
    });

    test('a streak runs across Feb 29 and the new year without breaking', () {
      final slots = [
        for (final d in eachDay(DateTime(2027, 12, 29), DateTime(2028, 3, 2)))
          Slot(d, d),
      ];
      final done = {for (final s in slots) s.start};
      final r = const StreakEngine().compute(
        slots: slots,
        contributionDates: done,
        today: DateTime(2028, 3, 2),
      );
      expect(r.currentStreak, slots.length);
      expect(r.missedCount, 0);
    });
  });

  group('time zones and daylight saving', () {
    test('day arithmetic is exact across DST changes in any zone', () {
      for (final range in [
        (DateTime(2026, 3, 7), DateTime(2026, 3, 10)), // US spring forward
        (DateTime(2026, 10, 24), DateTime(2026, 10, 27)), // EU fall back
        (DateTime(2026, 10, 31), DateTime(2026, 11, 3)), // US fall back
      ]) {
        final days = eachDay(range.$1, range.$2).toList();
        expect(days.length, 4);
        expect(days.every((d) => d.hour == 0 && d.minute == 0), isTrue);
        expect(daysBetween(range.$1, range.$2), 3);
      }
    });

    test('a due date is just a date: its key never changes with the zone', () {
      for (final d in [
        DateTime(2026, 3, 8),
        DateTime(2028, 2, 29),
        DateTime(2026, 12, 31),
      ]) {
        expect(fromDateKey(toDateKey(d)), d);
      }
      expect(toDateKey(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('weeks start on Monday regardless of the year boundary', () {
      expect(weekStart(DateTime(2027, 1, 1)), DateTime(2026, 12, 28)); // Friday
      expect(weekStart(DateTime(2026, 12, 28)), DateTime(2026, 12, 28));
      expect(
        weekStart(DateTime(2026, 12, 27)),
        DateTime(2026, 12, 21),
      ); // Sunday
    });
  });

  group('money edges', () {
    test('big amounts and Indian grouping format correctly', () {
      expect(Money.major(10000000).format(), '₹1,00,00,000');
      expect(Money.major(0).format(), '₹0');
    });

    test('currencies never mix', () {
      expect(
        () => Money.major(1, Currency.inr) + Money.major(1, Currency.usd),
        throwsA(anything),
      );
    });
  });

  group('restart and persistence (real file database)', () {
    late Directory dir;
    late File file;
    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      dir = Directory.systemTemp.createTempSync('savings_restart_');
      file = File('${dir.path}/app.sqlite');
    });
    tearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('data written in one session is there after the app is closed and reopened', () async {
      final now = DateTime(2026, 3, 2, 10);
      var db = AppDatabase(NativeDatabase(file));
      var challenges = DriftChallengeRepository(db, clock: () => now);
      var ledger = DriftLedgerRepository(db, clock: () => now);
      final c = await challenges.create(
        Challenge(
          id: '',
          title: 'Survives restart',
          target: Money.major(1000),
          startDate: DateTime(2026, 3, 1),
          strategyType: StrategyType.fixedDaily,
          frequency: Frequency.daily,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await ledger.confirmContribution(
        challengeId: c.id,
        amount: Money.major(250),
        occurredOn: DateTime(2026, 3, 2),
        kind: EntryKind.savings,
      );
      await db.close(); // "kill the app"

      db = AppDatabase(NativeDatabase(file));
      challenges = DriftChallengeRepository(db, clock: () => now);
      final all = await challenges.watchAll().first;
      expect(all.single.title, 'Survives restart');
      expect(await challenges.savedAmount(c.id), Money.major(250));
      // No duplicate-completion after restart either.
      ledger = DriftLedgerRepository(db, clock: () => now);
      expect((await ledger.forChallenge(c.id)), hasLength(1));
      await db.close();
    });

    test('the app never needs the network: no networking imports outside LAN transfer', () {
      final offenders = <String>[];
      for (final f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final text = f.readAsStringSync();
        final usesNet =
            text.contains("import 'package:http/") ||
            text.contains('HttpClient(') ||
            text.contains('WebSocket');
        final allowed = f.path
            .replaceAll('\\', '/')
            .endsWith('data/transfer/lan_transfer.dart');
        if (usesNet && !allowed) offenders.add(f.path);
      }
      expect(offenders, isEmpty);
    });
  });
}
