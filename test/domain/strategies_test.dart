import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/strategies/number_board_strategy.dart';
import 'package:smart_savings_challenge/domain/strategies/scheduled_strategies.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy_registry.dart';

int rs(int major) => major * 100; // rupees -> paise
Money inr(int major) => Money.major(major);

StrategyPlan board(Map<String, dynamic> params, int targetMajor) =>
    const NumberBoardStrategy().generate(
      StrategyRequest(
        currency: Currency.inr,
        params: params,
        target: inr(targetMajor),
      ),
    );

void main() {
  group('number board - linear', () {
    test(
      '20..2000 step 20 for 1,00,000: last box is trimmed so total is exact',
      () {
        final plan = board({
          'minMinor': rs(20),
          'incrementMinor': rs(20),
          'maxMinor': rs(2000),
        }, 100000);
        expect(plan.total, inr(100000));
        expect(plan.count, 100);
        expect(plan.items.first.amount, inr(20));
        expect(plan.items[98].amount, inr(1980));
        expect(
          plan.items.last.amount,
          inr(1000),
        ); // 2000 reduced by the 1,000 excess
        expect(plan.warnings, isNotEmpty);
        expect(plan.isBoard, isTrue);
      },
    );

    test('exact sequence needs no adjustment', () {
      // 10+20+30+40 = 100
      final plan = board({
        'minMinor': rs(10),
        'incrementMinor': rs(10),
        'maxMinor': rs(40),
      }, 100);
      expect(plan.items.map((i) => i.amount.minor ~/ 100), [10, 20, 30, 40]);
      expect(plan.warnings, isEmpty);
    });

    test('under target: last box grows when there is no max', () {
      final plan = board({
        'minMinor': rs(10),
        'incrementMinor': rs(10),
        'boxCount': 4,
      }, 130);
      expect(plan.total, inr(130));
      expect(plan.items.last.amount, inr(70));
    });

    test('under target with a max: extra boxes are appended', () {
      final plan = board({
        'minMinor': rs(10),
        'incrementMinor': rs(10),
        'maxMinor': rs(40),
      }, 250);
      expect(plan.total, inr(250));
      expect(plan.count, greaterThan(4));
      expect(
        plan.items.every(
          (i) => i.amount.minor >= rs(10) && i.amount.minor <= rs(40),
        ),
        isTrue,
      );
    });

    test('far over target removes boxes from the end and still matches', () {
      final plan = board({
        'minMinor': rs(100),
        'incrementMinor': rs(100),
        'maxMinor': rs(5000),
      }, 1000);
      expect(plan.total, inr(1000));
      expect(plan.items.every((i) => i.amount.minor > 0), isTrue);
    });

    test(
      'tiny remainder is merged instead of creating a box below the minimum',
      () {
        // 50+100+150 = 300; target 305 -> remainder 5 < min 50
        final plan = board({
          'minMinor': rs(50),
          'incrementMinor': rs(50),
          'maxMinor': rs(150),
        }, 305);
        expect(plan.total, inr(305));
        expect(plan.items.every((i) => i.amount.minor >= rs(50)), isTrue);
      },
    );

    test('always exact for many combinations', () {
      for (final target in [1000, 5000, 12345, 99999, 100000, 250000]) {
        for (final (min, inc, max) in [
          (10, 10, 500),
          (20, 20, 2000),
          (25, 25, 1000),
          (5, 5, 300),
        ]) {
          final plan = board({
            'minMinor': rs(min),
            'incrementMinor': rs(inc),
            'maxMinor': rs(max),
          }, target);
          expect(plan.total, inr(target), reason: '$target/$min/$inc/$max');
          expect(plan.items.every((i) => i.amount.minor > 0), isTrue);
        }
      }
    });
  });

  group('number board - other algorithms', () {
    test('equalSplit spreads the remainder', () {
      final plan = board({'algorithm': 'equalSplit', 'boxCount': 7}, 100);
      expect(plan.total, inr(100));
      expect(plan.count, 7);
      expect(
        plan.items
                    .map((i) => i.amount.minor ~/ 100)
                    .reduce((a, b) => a > b ? a : b) -
                14 <=
            1,
        isTrue,
      );
    });

    test('ascendingFit is ascending and exact', () {
      final plan = board({
        'algorithm': 'ascendingFit',
        'boxCount': 52,
        'minMinor': rs(10),
      }, 100000);
      expect(plan.total, inr(100000));
      final a = plan.items.map((i) => i.amount.minor).toList();
      for (var i = 1; i < a.length; i++) {
        expect(a[i] >= a[i - 1], isTrue, reason: 'index $i');
      }
    });

    test('shuffle keeps the total and is deterministic for a seed', () {
      final p = {
        'minMinor': rs(20),
        'incrementMinor': rs(20),
        'maxMinor': rs(2000),
        'shuffleSeed': 7,
      };
      final a = board(p, 100000), b = board(p, 100000);
      expect(a.total, inr(100000));
      expect(a.items.map((i) => i.amount), b.items.map((i) => i.amount));
      expect(
        a.items.map((i) => i.amount.minor).toList() ==
            (List.of(a.items.map((i) => i.amount.minor))..sort()),
        isFalse,
      );
    });

    test('validation errors are friendly', () {
      expect(
        () => board({'minMinor': rs(10), 'incrementMinor': rs(10)}, 100),
        throwsA(isA<StrategyConfigException>()),
      );
      expect(
        () => board({'algorithm': 'nope'}, 100),
        throwsA(isA<StrategyConfigException>()),
      );
      expect(
        () => const NumberBoardStrategy().generate(
          const StrategyRequest(currency: Currency.inr),
        ),
        throwsA(isA<StrategyConfigException>()),
      );
      expect(
        () => board({'algorithm': 'equalSplit', 'boxCount': 500}, 100),
        throwsA(isA<StrategyConfigException>()),
      );
    });
  });

  group('scheduled strategies', () {
    StrategyRequest req(
      Map<String, dynamic> p,
      DateTime s,
      DateTime e, [
      Money? target,
    ]) => StrategyRequest(
      currency: Currency.inr,
      params: p,
      startDate: s,
      endDate: e,
      target: target,
    );

    test('fixed daily counts leap years', () {
      final p2027 = const FixedDailyStrategy().generate(
        req({'amountMinor': rs(100)}, DateTime(2027), DateTime(2027, 12, 31)),
      );
      final p2028 = const FixedDailyStrategy().generate(
        req({'amountMinor': rs(100)}, DateTime(2028), DateTime(2028, 12, 31)),
      );
      expect(p2027.count, 365);
      expect(p2028.count, 366);
      expect(p2028.total, inr(36600));
    });

    test('progressive daily: day n saves n rupees, 365 days = 66,795', () {
      final plan = const ProgressiveDailyStrategy().generate(
        req(
          {
            'startAmountMinor': rs(1),
            'incrementMinor': rs(1),
            'durationDays': 365,
          },
          DateTime(2026),
          DateTime(2026, 12, 31),
        ),
      );
      expect(plan.total, inr(66795));
      expect(plan.items.first.dueDate, DateTime(2026));
      expect(plan.items.last.dueDate, DateTime(2026, 12, 31));
      expect(plan.items[4].amount, inr(5));
    });

    test('progressive daily can adjust the last day to a target', () {
      final plan = const ProgressiveDailyStrategy().generate(
        req(
          {
            'startAmountMinor': rs(1),
            'incrementMinor': rs(1),
            'durationDays': 10,
            'adjustLastToTarget': true,
          },
          DateTime(2026),
          DateTime(2026, 1, 10),
          inr(50),
        ),
      );
      expect(plan.total, inr(50));
      expect(plan.items.last.amount, inr(5)); // 10 -> 5 so 1+..+9 = 45, +5 = 50
    });

    test('progressive daily warns when plan misses the target', () {
      final plan = const ProgressiveDailyStrategy().generate(
        req(
          {
            'startAmountMinor': rs(1),
            'incrementMinor': rs(1),
            'durationDays': 10,
          },
          DateTime(2026),
          DateTime(2026, 1, 10),
          inr(100),
        ),
      );
      expect(plan.warnings.single, contains('short of the target'));
    });

    test('weekly: every Monday of 2026 = 52; Mon+Thu', () {
      final mon = const WeeklyStrategy().generate(
        req(
          {
            'weekdays': [1],
            'amountMinor': rs(500),
          },
          DateTime(2026),
          DateTime(2026, 12, 31),
        ),
      );
      expect(mon.count, 52);
      expect(mon.items.every((i) => i.dueDate!.weekday == 1), isTrue);
      final monThu = const WeeklyStrategy().generate(
        req(
          {
            'weekdays': [1, 4],
            'amountMinor': rs(500),
          },
          DateTime(2026, 1, 5),
          DateTime(2026, 1, 18),
        ),
      );
      expect(monThu.items.map((i) => i.dueDate!.day), [5, 8, 12, 15]);
      expect(monThu.total, inr(2000));
    });

    test(
      'monthly clamps to the last day of short months and handles leap years',
      () {
        final plan = const MonthlyStrategy().generate(
          req(
            {'dayOfMonth': 31, 'amountMinor': rs(2000)},
            DateTime(2027, 1, 1),
            DateTime(2027, 6, 30),
          ),
        );
        expect(plan.items.map((i) => i.dueDate!.day), [31, 28, 31, 30, 31, 30]);
        final leap = const MonthlyStrategy().generate(
          req(
            {'dayOfMonth': 30, 'amountMinor': rs(1)},
            DateTime(2028, 2, 1),
            DateTime(2028, 2, 29),
          ),
        );
        expect(leap.items.single.dueDate, DateTime(2028, 2, 29));
        expect(plan.total, inr(12000));
      },
    );

    test('monthly skips a first due date that is before the start date', () {
      final plan = const MonthlyStrategy().generate(
        req(
          {'dayOfMonth': 5, 'amountMinor': rs(100)},
          DateTime(2026, 3, 10),
          DateTime(2026, 6, 30),
        ),
      );
      expect(plan.items.first.dueDate, DateTime(2026, 4, 5));
      expect(plan.count, 3);
    });

    test('52-week: total 1378 x base, reverse order supported', () {
      final plan = const FiftyTwoWeekStrategy().generate(
        req(
          {'baseMinor': rs(10)},
          DateTime(2026, 1, 5),
          DateTime(2026, 12, 31),
        ),
      );
      expect(plan.total, inr(13780));
      expect(plan.items[1].dueDate, DateTime(2026, 1, 12));
      final rev = const FiftyTwoWeekStrategy().generate(
        req(
          {'baseMinor': rs(10), 'reverse': true},
          DateTime(2026, 1, 5),
          DateTime(2026, 12, 31),
        ),
      );
      expect(rev.items.first.amount, inr(520));
      expect(rev.total, inr(13780));
    });

    test('custom: weekdays + sundays + twice a month', () {
      final plan = const CustomStrategy().generate(
        req(
          {
            'rules': [
              {
                'kind': 'weekdays',
                'weekdays': [1, 2, 3, 4, 5],
                'amountMinor': rs(100),
              },
              {
                'kind': 'weekdays',
                'weekdays': [7],
                'amountMinor': rs(500),
              },
              {
                'kind': 'monthDays',
                'days': [1, 15],
                'amountMinor': rs(1000),
              },
            ],
          },
          DateTime(2026, 2, 1),
          DateTime(2026, 2, 28),
        ),
      );
      // Feb 2026: 20 weekdays, 4 Sundays, two monthly dates
      expect(plan.count, 20 + 4 + 2);
      expect(plan.total, inr(20 * 100 + 4 * 500 + 2 * 1000));
      final dates = plan.items.map((i) => i.dueDate!).toList();
      expect([...dates]..sort(), dates);
    });

    test('custom: 31st rule lands on the last day of short months once', () {
      final plan = const CustomStrategy().generate(
        req(
          {
            'rules': [
              {
                'kind': 'monthDays',
                'days': [31],
                'amountMinor': rs(1),
              },
            ],
          },
          DateTime(2027, 2, 1),
          DateTime(2027, 4, 30),
        ),
      );
      expect(plan.items.map((i) => i.dueDate!.day), [28, 31, 30]);
    });

    test('custom: everyNDays and oneOff', () {
      final plan = const CustomStrategy().generate(
        req(
          {
            'rules': [
              {'kind': 'everyNDays', 'n': 10, 'amountMinor': rs(5)},
              {'kind': 'oneOff', 'date': '2026-01-15', 'amountMinor': rs(100)},
            ],
          },
          DateTime(2026, 1, 1),
          DateTime(2026, 1, 31),
        ),
      );
      expect(plan.count, 4 + 1);
    });

    test('invalid input gives friendly errors', () {
      expect(
        () => const WeeklyStrategy().generate(
          req(
            {
              'weekdays': [9],
              'amountMinor': 1,
            },
            DateTime(2026),
            DateTime(2026, 2),
          ),
        ),
        throwsA(isA<StrategyConfigException>()),
      );
      expect(
        () => const FixedDailyStrategy().generate(
          req({'amountMinor': 100}, DateTime(2026, 2), DateTime(2026, 1)),
        ),
        throwsA(isA<StrategyConfigException>()),
      );
      expect(
        () => const WeeklyStrategy().generate(
          req(
            {
              'weekdays': [1],
              'amountMinor': 100,
            },
            DateTime(2026, 1, 1),
            DateTime(2026, 1, 1),
          ),
        ),
        throwsA(isA<StrategyConfigException>()),
      );
    });
  });

  group('registry', () {
    test('has every strategy type implemented', () {
      final reg = StrategyRegistry.defaults();
      for (final t in StrategyType.values) {
        expect(reg.forType(t).type, t);
      }
    });
  });
}
