import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/domain/engines/analytics_engine.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/entities/ledger_entry.dart';

int _n = 0;
LedgerEntry entry(
  DateTime on,
  int major, {
  EntryKind kind = EntryKind.savings,
  StrategyType? strategy,
  EntryType type = EntryType.contribution,
}) => LedgerEntry(
  id: 'e${_n++}',
  challengeId: 'c1',
  amount: Money.major(major),
  occurredOn: on,
  kind: kind,
  entryType: type,
  strategyType: strategy,
  createdAt: on,
);

AnalyticsChallenge challenge(
  List<LedgerEntry> entries, {
  List<(DateTime, int)> schedule = const [],
  StrategyType type = StrategyType.fixedDaily,
}) => AnalyticsChallenge(
  id: 'c1',
  title: 'Trip',
  strategyType: type,
  entries: entries,
  schedule: schedule,
);

void main() {
  const engine = AnalyticsEngine();
  final today = DateTime(2026, 3, 31);

  test('granularity follows the range length', () {
    expect(AnalyticsEngine.granularityFor(7), Granularity.day);
    expect(AnalyticsEngine.granularityFor(31), Granularity.day);
    expect(AnalyticsEngine.granularityFor(90), Granularity.week);
    expect(AnalyticsEngine.granularityFor(365), Granularity.month);
  });

  test('daily buckets cover every day, zero-filled, and sum correctly', () {
    final r = engine.compute(
      challenges: [
        challenge([
          entry(DateTime(2026, 3, 25), 100),
          entry(DateTime(2026, 3, 25), 50),
          entry(DateTime(2026, 3, 29), 200),
        ]),
      ],
      from: DateTime(2026, 3, 25),
      to: today,
      today: today,
    );
    expect(r.buckets, hasLength(7));
    expect(r.buckets.first.netMinor, Money.major(150).minor);
    expect(r.buckets[1].netMinor, 0);
    expect(r.totalMinor, Money.major(350).minor);
    expect(r.activeDays, 2);
    expect(r.bestDayMinor, Money.major(200).minor);
    expect(r.averagePerActiveDayMinor, Money.major(175).minor);
  });

  test('reversals net out: an undone entry never inflates the chart', () {
    final r = engine.compute(
      challenges: [
        challenge([
          entry(DateTime(2026, 3, 30), 100),
          entry(DateTime(2026, 3, 30), -100, type: EntryType.reversal),
        ]),
      ],
      from: DateTime(2026, 3, 24),
      to: today,
      today: today,
    );
    expect(r.totalMinor, 0);
    expect(r.activeDays, 0);
    expect(r.isEmpty, isTrue);
  });

  test('savings and investment are reported separately', () {
    final r = engine.compute(
      challenges: [
        challenge([
          entry(DateTime(2026, 3, 30), 100),
          entry(DateTime(2026, 3, 30), 40, kind: EntryKind.investment),
        ]),
      ],
      from: DateTime(2026, 3, 24),
      to: today,
      today: today,
    );
    expect(r.savingsMinor, Money.major(100).minor);
    expect(r.investmentMinor, Money.major(40).minor);
    expect(
      r.buckets[r.buckets.length - 2].investmentMinor,
      Money.major(40).minor,
    );
  });

  test('strategy distribution uses the entry strategy, falling back to the challenge', () {
    final r = engine.compute(
      challenges: [
        challenge([
          entry(DateTime(2026, 3, 30), 100, strategy: StrategyType.numberBoard),
          entry(DateTime(2026, 3, 30), 60),
        ]),
      ],
      from: DateTime(2026, 3, 24),
      to: today,
      today: today,
    );
    expect(r.byStrategy[StrategyType.numberBoard], Money.major(100).minor);
    expect(r.byStrategy[StrategyType.fixedDaily], Money.major(60).minor);
  });

  test(
    'progress is cumulative, includes pre-range savings, and tracks the plan',
    () {
      final r = engine.compute(
        challenges: [
          challenge(
            [
              entry(DateTime(2026, 3, 1), 500), // before the range
              entry(DateTime(2026, 3, 30), 100),
            ],
            schedule: [
              (DateTime(2026, 3, 1), Money.major(500).minor),
              (DateTime(2026, 3, 30), Money.major(100).minor),
              (DateTime(2026, 3, 31), Money.major(100).minor),
            ],
          ),
        ],
        from: DateTime(2026, 3, 29),
        to: today,
        today: today,
      );
      expect(r.progress.first.actualMinor, Money.major(500).minor);
      expect(r.progress[1].actualMinor, Money.major(600).minor);
      expect(r.progress.last.actualMinor, Money.major(600).minor);
      expect(r.progress.first.expectedMinor, Money.major(500).minor);
      expect(r.progress.last.expectedMinor, Money.major(700).minor);
      expect(r.hasExpected, isTrue);
    },
  );

  test(
    'no schedule means no expected line; future days are clamped to today',
    () {
      final r = engine.compute(
        challenges: [
          challenge([entry(DateTime(2026, 3, 30), 10)]),
        ],
        from: DateTime(2026, 3, 29),
        to: DateTime(2026, 4, 30),
        today: today,
      );
      expect(r.hasExpected, isFalse);
      expect(r.to, today);
    },
  );

  test('weekly buckets are Mon-Sun clipped to the range; monthly by calendar month', () {
    final weekly = engine.compute(
      challenges: [
        challenge([entry(DateTime(2026, 3, 4), 10)]),
      ],
      from: DateTime(2026, 3, 4), // Wednesday
      to: today,
      today: today,
      granularity: Granularity.week,
    );
    expect(weekly.buckets.first.start, DateTime(2026, 3, 4));
    expect(weekly.buckets.first.end, DateTime(2026, 3, 8));
    expect(weekly.buckets.last.end, today);
    expect(weekly.buckets.first.netMinor, Money.major(10).minor);

    final monthly = engine.compute(
      challenges: [
        challenge([
          entry(DateTime(2026, 1, 15), 10),
          entry(DateTime(2026, 3, 15), 20),
        ]),
      ],
      from: DateTime(2026, 1, 10),
      to: today,
      today: today,
      granularity: Granularity.month,
    );
    expect(monthly.buckets, hasLength(3));
    expect(monthly.buckets.map((b) => b.netMinor), [
      Money.major(10).minor,
      0,
      Money.major(20).minor,
    ]);
  });
}
