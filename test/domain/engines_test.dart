import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/domain/engines/goal_prediction.dart';
import 'package:smart_savings_challenge/domain/engines/ledger_stats.dart';
import 'package:smart_savings_challenge/domain/engines/slot.dart';
import 'package:smart_savings_challenge/domain/engines/streak_engine.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/entities/ledger_entry.dart';
import 'package:smart_savings_challenge/domain/strategies/scheduled_strategies.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy.dart';

DateTime d(int day, [int month = 1]) => DateTime(2026, month, day);
List<Slot> daily(int from, int to) => [
  for (var i = from; i <= to; i++) Slot(d(i), d(i)),
];
const engine = StreakEngine();

LedgerEntry entry(
  String id,
  DateTime on,
  int major, {
  String? reverses,
  EntryType type = EntryType.contribution,
}) => LedgerEntry(
  id: id,
  challengeId: 'c',
  amount: Money.major(major),
  occurredOn: on,
  kind: EntryKind.savings,
  entryType: reverses != null ? EntryType.reversal : type,
  reversesId: reverses,
  createdAt: on,
);

void main() {
  group('streak engine', () {
    test(
      'counts consecutive met slots, breaks on a miss, open slot is pending',
      () {
        final r = engine.compute(
          slots: daily(1, 10),
          contributionDates: [d(1), d(2), d(3), d(5), d(6)],
          today: d(7),
        );
        expect(r.currentStreak, 2); // 5, 6
        expect(r.longestStreak, 3); // 1, 2, 3
        expect(r.missedSlots, [Slot(d(4), d(4))]);
        expect(r.pendingSlot, Slot(d(7), d(7)));
        expect(r.history.map((h) => h.length), [3, 2]);
        expect(r.lastContributionDate, d(6));
      },
    );

    test('opening the app or an unmet today never changes the streak', () {
      final a = engine.compute(
        slots: daily(1, 5),
        contributionDates: [d(1), d(2), d(3), d(4)],
        today: d(5),
      );
      expect(a.currentStreak, 4);
      expect(a.pendingSlot, isNotNull);
      final b = engine.compute(
        slots: daily(1, 5),
        contributionDates: [d(1), d(2), d(3), d(4), d(5)],
        today: d(5),
      );
      expect(b.currentStreak, 5);
    });

    test('streak is 0 after yesterday was missed', () {
      final r = engine.compute(
        slots: daily(1, 5),
        contributionDates: [d(1), d(2), d(3)],
        today: d(5),
      );
      expect(r.currentStreak, 0);
      expect(r.longestStreak, 3);
      expect(r.missedCount, 1);
    });

    test('several contributions on one day count once', () {
      final r = engine.compute(
        slots: daily(1, 3),
        contributionDates: [d(1), d(1), d(1), d(2)],
        today: d(3),
      );
      expect(r.currentStreak, 2);
      expect(r.metSlots, 2);
    });

    test('future slots are ignored', () {
      final r = engine.compute(
        slots: daily(1, 30),
        contributionDates: [d(1)],
        today: d(1),
      );
      expect(r.currentStreak, 1);
      expect(r.dueSlots, 1);
    });

    test('Mon + Thu schedule: missed Thursday is a miss; streak follows schedule not days', () {
      final plan = const WeeklyStrategy().generate(
        StrategyRequest(
          currency: Currency.inr,
          params: {
            'weekdays': [1, 4],
            'amountMinor': 50000,
          },
          startDate: DateTime(2026, 1, 5),
          endDate: DateTime(2026, 1, 25),
        ),
      );
      final slots = SlotBuilder.fromPlan(plan); // Jan 5, 8, 12, 15, 19, 22
      expect(slots.length, 6);
      // Monday 5 confirmed, Thursday 8 not, Monday 12 confirmed. Today = Fri 9: Thursday missed.
      var r = engine.compute(
        slots: slots,
        contributionDates: [d(5)],
        today: DateTime(2026, 1, 9),
      );
      expect(r.currentStreak, 0);
      expect(r.missedSlots.single.start, d(8));
      // Today is Thursday 8 itself and unsaved: still pending, streak intact.
      r = engine.compute(
        slots: slots,
        contributionDates: [d(5)],
        today: DateTime(2026, 1, 8),
      );
      expect(r.currentStreak, 1);
      expect(r.missedCount, 0);
      // Next Monday 12 saved after the miss: streak restarts at 1, longest stays 1.
      r = engine.compute(
        slots: slots,
        contributionDates: [d(5), d(12)],
        today: DateTime(2026, 1, 12),
      );
      expect(r.currentStreak, 1);
      expect(r.missedCount, 1);
    });

    test('weekly consistency counts only fully resolved weeks', () {
      final slots = [
        Slot(d(5), d(5)), Slot(d(8), d(8)), // week 1 (both met)
        Slot(d(12), d(12)), Slot(d(15), d(15)), // week 2 (one missed)
        Slot(d(19), d(19)), Slot(d(22), d(22)), // week 3 (still open)
      ];
      final r = engine.compute(
        slots: slots,
        contributionDates: [d(5), d(8), d(12), d(19)],
        today: d(19),
      );
      expect(
        r.weeklyConsistencyPercent,
        50,
      ); // week1 full, week2 not; week3 unresolved
    });

    test('paused periods are skipped and do not break the streak', () {
      final r = engine.compute(
        slots: daily(1, 8),
        contributionDates: [d(1), d(2), d(3), d(7)],
        today: d(8),
        pausedRanges: [DateRange(d(4), d(6))],
      );
      expect(r.missedCount, 0);
      expect(r.currentStreak, 4); // 1,2,3 then 7 (4-6 paused)
    });

    test('milestones', () {
      expect(StreakEngine.reachedMilestones(8), [3, 7]);
      expect(StreakEngine.nextMilestone(8), 14);
      expect(StreakEngine.nextMilestone(365), isNull);
      expect(StreakEngine.milestones, [3, 7, 14, 30, 50, 100, 365]);
    });
  });

  group('period slots for boards', () {
    test('weekly periods are Mon-Sun clipped to the range', () {
      final s = SlotBuilder.periods(
        Frequency.weekly,
        DateTime(2026, 1, 7),
        DateTime(2026, 1, 20),
      );
      expect(s.first, Slot(d(7), d(11)));
      expect(s[1], Slot(d(12), d(18)));
      expect(s.last, Slot(d(19), d(20)));
    });

    test('monthly periods follow calendar months (leap February)', () {
      final s = SlotBuilder.periods(
        Frequency.monthly,
        DateTime(2028, 1, 15),
        DateTime(2028, 3, 10),
      );
      expect(s.map((e) => e.end.day), [31, 29, 10]);
    });

    test('any contribution inside a weekly period satisfies it', () {
      final slots = SlotBuilder.periods(Frequency.weekly, d(5), d(25));
      final r = engine.compute(
        slots: slots,
        contributionDates: [d(7), d(14), d(21)],
        today: d(25),
      );
      expect(r.currentStreak, 3);
    });
  });

  group('goal prediction', () {
    const p = GoalPredictionEngine();
    StrategyPlan planFor(int days) => const FixedDailyStrategy().generate(
      StrategyRequest(
        currency: Currency.inr,
        params: {'amountMinor': 10000}, // 100/day
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 1, 1).add(Duration(days: days - 1)),
      ),
    );

    test('completed', () {
      final r = p.predict(
        target: Money.major(100),
        saved: Money.major(100),
        today: d(1),
        startDate: d(1),
      );
      expect(r.basis, PredictionBasis.completed);
    });

    test('schedule based: finish date comes from remaining planned items', () {
      final plan = planFor(30); // 3000 total
      final r = p.predict(
        target: plan.total,
        saved: Money.major(500),
        today: d(5),
        startDate: d(1),
        scheduledPlan: plan,
      );
      expect(r.basis, PredictionBasis.schedule);
      expect(r.estimatedDate, d(30));
      expect(r.isBehind, isFalse); // planned by the 5th = 500, saved 500
    });

    test('schedule based reports being behind', () {
      final plan = planFor(30);
      final r = p.predict(
        target: plan.total,
        saved: Money.major(200),
        today: d(5),
        startDate: d(1),
        scheduledPlan: plan,
      );
      expect(r.behindBy, Money.major(300));
      expect(r.isBehind, isTrue);
    });

    test('pace based for boards', () {
      final net = [
        for (var i = 1; i <= 10; i++) (d(i), 10000),
      ]; // 100 per day over 10 days
      final r = p.predict(
        target: Money.major(2000),
        saved: Money.major(1000),
        today: d(10),
        startDate: d(1),
        recentNetByDay: net,
      );
      expect(r.basis, PredictionBasis.pace);
      expect(r.estimatedDate, d(20)); // 1000 remaining at 100/day
    });

    test('no data => no prediction', () {
      final r = p.predict(
        target: Money.major(2000),
        saved: const Money.zero(),
        today: d(10),
        startDate: d(1),
      );
      expect(r.basis, PredictionBasis.none);
      expect(r.estimatedDate, isNull);
    });
  });

  group('ledger stats and net days', () {
    test(
      'reversals cancel and are excluded from counts, highest and streak days',
      () {
        final entries = [
          entry('a', d(5), 100),
          entry('b', d(5), 700),
          entry('r', d(5), -700, reverses: 'b'),
          entry('c', d(6), 300),
        ];
        final s = LedgerStats.compute(entries, d(6), Currency.inr);
        expect(s.total, Money.major(400));
        expect(s.today, Money.major(300));
        expect(s.highest, Money.major(300)); // the 700 was reversed
        expect(s.completedCount, 2);
        expect(s.averageDaily, Money.major(200)); // 400 over 2 days
        expect(contributionDays(entries), {d(5), d(6)});
      },
    );

    test('a fully reversed day no longer counts toward streaks', () {
      final entries = [
        entry('a', d(5), 100),
        entry('r', d(5), -100, reverses: 'a'),
      ];
      expect(contributionDays(entries), isEmpty);
    });

    test('week and month totals', () {
      final entries = [
        entry('a', d(5), 10),
        entry('b', d(12), 20),
        entry('c', d(14), 30),
      ];
      final s = LedgerStats.compute(entries, d(14), Currency.inr);
      expect(s.thisWeek, Money.major(50)); // Mon 12..Sun 18
      expect(s.thisMonth, Money.major(60));
    });
  });

  group('parseMoney', () {
    test('parses common formats', () {
      expect(parseMoney('1,00,000', Currency.inr), Money.major(100000));
      expect(parseMoney('₹ 250.5', Currency.inr), const Money(25050));
      expect(parseMoney('250', Currency.jpy), Money.major(250, Currency.jpy));
    });
    test('rejects bad input', () {
      expect(parseMoney('', Currency.inr), isNull);
      expect(parseMoney('-5', Currency.inr), isNull);
      expect(parseMoney('1.234', Currency.inr), isNull);
      expect(parseMoney('abc', Currency.inr), isNull);
      expect(parseMoney('10.5', Currency.jpy), isNull);
    });
  });
}
