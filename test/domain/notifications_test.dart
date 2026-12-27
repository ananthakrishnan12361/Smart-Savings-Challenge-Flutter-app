import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';
import 'package:smart_savings_challenge/data/repositories/notification_log_repository_impl.dart';
import 'package:smart_savings_challenge/data/repositories/settings_repository_impl.dart';
import 'package:smart_savings_challenge/domain/engines/slot.dart';
import 'package:smart_savings_challenge/domain/entities/enums.dart';
import 'package:smart_savings_challenge/domain/entities/notification.dart';
import 'package:smart_savings_challenge/domain/notifications/notification_gateway.dart';
import 'package:smart_savings_challenge/domain/notifications/reminder_planner.dart';
import 'package:smart_savings_challenge/domain/services/challenge_planner.dart';
import 'package:smart_savings_challenge/domain/strategies/strategy_registry.dart';
import 'package:smart_savings_challenge/domain/usecases/challenge_service.dart';
import 'package:smart_savings_challenge/domain/usecases/notification_service.dart';
import 'package:smart_savings_challenge/domain/usecases/overview_usecase.dart';
import 'package:smart_savings_challenge/domain/usecases/savings_service.dart';

import '../data/test_helpers.dart';

DateTime d(int y, int m, int day) => DateTime(y, m, day);
Slot day(int y, int m, int dd) => Slot(d(y, m, dd), d(y, m, dd));

ReminderTarget target(
  List<Slot> slots, {
  Set<DateTime> done = const {},
  List<DateRange> paused = const [],
}) => ReminderTarget(
  challengeId: 'c1',
  title: 'Trip',
  slots: slots,
  doneDays: done,
  pausedRanges: paused,
);

class FakeGateway implements NotificationGateway {
  List<PlannedNotification> scheduled = [];
  final shown = <PlannedNotification>[];
  int replaceCalls = 0;
  @override
  bool get isSupported => true;
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> replaceScheduled(List<PlannedNotification> items) async {
    replaceCalls++;
    scheduled = items;
  }

  @override
  Future<void> show(PlannedNotification n) async => shown.add(n);
}

void main() {
  const planner = ReminderPlanner();
  const prefs = NotificationPrefs(); // 20:00 reminder, 09:00 missed
  final now = DateTime(2026, 3, 2, 10); // Monday 10:00

  group('ReminderPlanner', () {
    test('schedules a reminder at the chosen time for each due day', () {
      final plan = planner.plan(
        now: now,
        prefs: prefs,
        targets: [
          target([day(2026, 3, 2), day(2026, 3, 3)]),
        ],
      );
      final reminders = plan.scheduled
          .where((n) => n.kind == NotificationKind.reminder)
          .toList();
      expect(reminders.map((n) => n.when), [
        DateTime(2026, 3, 2, 20),
        DateTime(2026, 3, 3, 20),
      ]);
      expect(plan.delivered, isEmpty);
    });

    test('a slot already satisfied gets no reminder and no missed notice', () {
      final plan = planner.plan(
        now: now,
        prefs: prefs,
        targets: [
          target([day(2026, 3, 2)], done: {d(2026, 3, 2)}),
        ],
      );
      expect(plan.scheduled, isEmpty);
      expect(plan.delivered, isEmpty);
    });

    test('missed notice is next morning and only for unmet slots', () {
      final plan = planner.plan(
        now: now,
        prefs: prefs,
        targets: [
          target([day(2026, 3, 2)]),
        ],
      );
      final missed = plan.scheduled.singleWhere(
        (n) => n.kind == NotificationKind.missed,
      );
      expect(missed.when, DateTime(2026, 3, 3, 9));
      expect(missed.dedupeKey, 'missed:c1:2026-03-02');
    });

    test(
      'a passed, unmet slot lands in delivered (history), not scheduled',
      () {
        final plan = planner.plan(
          now: now,
          prefs: prefs,
          targets: [
            target([day(2026, 3, 1)]),
          ], // yesterday
        );
        expect(plan.scheduled, isEmpty);
        expect(
          plan.delivered.map((n) => n.kind),
          contains(NotificationKind.missed),
        );
      },
    );

    test('slots older than the lookback are ignored', () {
      final plan = planner.plan(
        now: now,
        prefs: prefs,
        targets: [
          target([day(2026, 2, 1)]),
        ],
      );
      expect(plan.scheduled, isEmpty);
      expect(plan.delivered, isEmpty);
    });

    test('reminder time already passed today goes to history, not the OS', () {
      final late = DateTime(2026, 3, 2, 21);
      final plan = planner.plan(
        now: late,
        prefs: prefs,
        targets: [
          target([day(2026, 3, 2)]),
        ],
      );
      expect(
        plan.scheduled.where((n) => n.kind == NotificationKind.reminder),
        isEmpty,
      );
      expect(
        plan.delivered.where((n) => n.kind == NotificationKind.reminder),
        hasLength(1),
      );
    });

    test('disabled prefs, unselected weekdays and paused days are respected', () {
      expect(
        planner
            .plan(
              now: now,
              prefs: prefs.copyWith(enabled: false),
              targets: [
                target([day(2026, 3, 2)]),
              ],
            )
            .scheduled,
        isEmpty,
      );
      // Monday is not selected: no reminder, but the missed notice still fires.
      final noMonday = planner.plan(
        now: now,
        prefs: prefs.copyWith(weekdays: {2, 3, 4, 5, 6, 7}),
        targets: [
          target([day(2026, 3, 2)]),
        ],
      );
      expect(noMonday.scheduled.map((n) => n.kind), [NotificationKind.missed]);
      // Paused: nothing at all.
      final paused = planner.plan(
        now: now,
        prefs: prefs,
        targets: [
          target(
            [day(2026, 3, 2)],
            paused: [DateRange(d(2026, 3, 1), d(2026, 3, 5))],
          ),
        ],
      );
      expect(paused.scheduled, isEmpty);
      expect(paused.delivered, isEmpty);
    });

    test('missed notices can be switched off', () {
      final plan = planner.plan(
        now: now,
        prefs: prefs.copyWith(missedEnabled: false),
        targets: [
          target([day(2026, 3, 2)]),
        ],
      );
      expect(plan.scheduled.map((n) => n.kind), [NotificationKind.reminder]);
    });

    test('multi-day slot reminds on its first and last day', () {
      final plan = planner.plan(
        now: now,
        prefs: prefs,
        targets: [
          target([Slot(d(2026, 3, 2), d(2026, 3, 8))]),
        ],
      );
      final days = plan.scheduled
          .where((n) => n.kind == NotificationKind.reminder)
          .map((n) => n.when.day);
      expect(days, [2, 8]);
    });

    test('horizon and cap bound how many alarms are scheduled', () {
      final slots = [for (var i = 0; i < 90; i++) day(2026, 3, 2 + i % 28)];
      final plan = const ReminderPlanner(
        maxScheduled: 5,
        horizonDays: 7,
      ).plan(now: now, prefs: prefs, targets: [target(slots)]);
      expect(plan.scheduled, hasLength(5));
      final within = DateTime(2026, 3, 10);
      expect(plan.scheduled.every((n) => n.when.isBefore(within)), isTrue);
    });

    test('platform ids are stable and unique per key', () {
      final a = PlannedNotification(
        dedupeKey: 'reminder:c1:2026-03-02',
        kind: NotificationKind.reminder,
        title: '',
        body: '',
        when: now,
      );
      final b = PlannedNotification(
        dedupeKey: 'reminder:c1:2026-03-03',
        kind: NotificationKind.reminder,
        title: '',
        body: '',
        when: now,
      );
      expect(a.platformId, a.platformId);
      expect(a.platformId, isNot(b.platformId));
      expect(a.platformId, greaterThanOrEqualTo(0));
    });

    test('events: highest streak milestone and goal completion only', () {
      final events = planner.events(
        now: now,
        prefs: prefs,
        snapshots: const [
          ProgressSnapshot(
            challengeId: 'c1',
            title: 'Trip',
            currentStreak: 8,
            isComplete: true,
          ),
        ],
      );
      expect(events.map((e) => e.dedupeKey), [
        'completed:c1',
        'milestone:c1:7',
      ]);
      expect(
        planner.events(
          now: now,
          prefs: prefs.copyWith(
            milestoneEnabled: false,
            completionEnabled: false,
          ),
          snapshots: const [
            ProgressSnapshot(
              challengeId: 'c1',
              title: 'Trip',
              currentStreak: 8,
              isComplete: true,
            ),
          ],
        ),
        isEmpty,
      );
    });

    test('prefs survive a JSON round trip and bad data falls back safely', () {
      final p = prefs.copyWith(reminderMinutes: 7 * 60 + 30, weekdays: {1, 5});
      expect(NotificationPrefs.fromJson(p.toJson()), p);
      final bad = NotificationPrefs.fromJson({
        'reminderMinutes': 99999,
        'weekdays': [0, 9],
      });
      expect(bad.reminderMinutes, 20 * 60);
      expect(bad.weekdays, {1, 2, 3, 4, 5, 6, 7});
    });
  });

  group('NotificationService + log repository', () {
    late Fixture f;
    late DateTime clockNow;
    late FakeGateway gateway;
    late ChallengeService challenges;
    late SavingsService savings;
    late NotificationService service;
    late DriftNotificationLogRepository logs;

    setUp(() {
      f = Fixture();
      clockNow = DateTime(2026, 3, 2, 10);
      gateway = FakeGateway();
      final registry = StrategyRegistry.defaults();
      final cp = ChallengePlanner(registry);
      final overviews = OverviewUseCase(
        challenges: f.challenges,
        ledger: f.ledger,
        planner: cp,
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
      logs = DriftNotificationLogRepository(f.db);
      service = NotificationService(
        overviews: overviews,
        planner: cp,
        logs: logs,
        settings: DriftSettingsRepository(f.db),
        gateway: gateway,
        clock: () => clockNow,
      );
    });
    tearDown(() => f.close());

    Future<String> daily() async => (await challenges.create(
      NewChallengeInput(
        title: 'Daily',
        currency: Currency.inr,
        strategyType: StrategyType.fixedDaily,
        params: {'amountMinor': 10000},
        startDate: DateTime(2026, 3, 1),
        endDate: DateTime(2026, 3, 31),
      ),
    )).id;

    test(
      'reconcile schedules reminders and logs a missed yesterday once',
      () async {
        await daily();
        await service.reconcile();
        await service.reconcile(); // idempotent
        expect(gateway.scheduled, isNotEmpty);
        expect(
          gateway.scheduled.first.when.isAfter(clockNow),
          isTrue,
          reason: 'only future notifications go to the OS',
        );
        final history = await logs.watchAll().first;
        final keys = history.map((l) => l.dedupeKey).toList();
        expect(keys.toSet().length, keys.length, reason: 'no duplicates');
        expect(
          keys,
          contains('missed:${history.first.challengeId}:2026-03-01'),
        );
        expect(await logs.watchUnreadCount().first, history.length);
      },
    );

    test(
      'recording today cancels today\'s reminder and its missed notice',
      () async {
        final id = await daily();
        await service.reconcile();
        final before = gateway.scheduled.map((n) => n.dedupeKey).toSet();
        expect(before, contains('reminder:$id:2026-03-02'));
        expect(before, contains('missed:$id:2026-03-02'));

        await savings.confirm(
          challengeId: id,
          amount: Money.major(100),
          on: DateTime(2026, 3, 2),
        );
        await service.reconcile();
        final after = gateway.scheduled.map((n) => n.dedupeKey).toSet();
        expect(after, isNot(contains('reminder:$id:2026-03-02')));
        expect(after, isNot(contains('missed:$id:2026-03-02')));
        expect(after, contains('reminder:$id:2026-03-03'));
      },
    );

    test('paused and disabled challenges schedule nothing', () async {
      final id = await daily();
      await challenges.pause(id);
      await service.reconcile();
      expect(gateway.scheduled, isEmpty);

      await challenges.resume(id);
      await service.savePrefs(const NotificationPrefs(enabled: false));
      await service.reconcile();
      expect(gateway.scheduled, isEmpty);
    });

    test('completing a goal shows the celebration exactly once', () async {
      final id = await challenges
          .create(
            NewChallengeInput(
              title: 'Tiny',
              currency: Currency.inr,
              strategyType: StrategyType.fixedDaily,
              params: {'amountMinor': 10000},
              startDate: DateTime(2026, 3, 1),
              endDate: DateTime(2026, 3, 1),
            ),
          )
          .then((c) => c.id);
      await savings.confirm(
        challengeId: id,
        amount: Money.major(100),
        on: DateTime(2026, 3, 1),
      );
      await service.reconcile();
      await service.reconcile();
      expect(
        gateway.shown.where((n) => n.kind == NotificationKind.completed),
        hasLength(1),
      );
    });

    test('log repository: dedupe, mark read, clear', () async {
      NotificationLog log(String key) => NotificationLog(
        id: 'id-$key',
        kind: NotificationKind.reminder,
        title: 't',
        body: 'b',
        dedupeKey: key,
        deliveredAt: clockNow,
      );
      expect(await logs.insertIfAbsent(log('a')), isTrue);
      expect(await logs.insertIfAbsent(log('a')), isFalse);
      expect(await logs.insertIfAbsent(log('b')), isTrue);
      expect(await logs.watchUnreadCount().first, 2);
      await logs.markRead('id-a');
      expect(await logs.watchUnreadCount().first, 1);
      await logs.markAllRead();
      expect(await logs.watchUnreadCount().first, 0);
      await logs.clear();
      expect(await logs.watchAll().first, isEmpty);
    });
  });
}
