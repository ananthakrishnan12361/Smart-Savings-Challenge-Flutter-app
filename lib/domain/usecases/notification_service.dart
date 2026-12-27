import 'package:uuid/uuid.dart';

import '../../core/utils/calendar.dart';
import '../engines/ledger_stats.dart';
import '../engines/slot.dart';
import '../entities/enums.dart';
import '../entities/notification.dart';
import '../notifications/notification_gateway.dart';
import '../notifications/reminder_planner.dart';
import '../repositories/notification_log_repository.dart';
import '../repositories/settings_repository.dart';
import '../services/challenge_planner.dart';
import '../services/pause_history.dart';
import 'overview_usecase.dart';

const notificationPrefsKey = 'notification_prefs';
const _permissionAskedKey = 'notification_permission_asked';

/// Keeps the OS schedule and the in-app history in line with the database.
/// [reconcile] is idempotent: call it after anything changes.
class NotificationService {
  NotificationService({
    required this.overviews,
    required this.planner,
    required this.logs,
    required this.settings,
    required this.gateway,
    required this.clock,
    this.reminders = const ReminderPlanner(),
  });

  final OverviewUseCase overviews;
  final ChallengePlanner planner;
  final NotificationLogRepository logs;
  final SettingsRepository settings;
  final NotificationGateway gateway;
  final DateTime Function() clock;
  final ReminderPlanner reminders;

  Future<void> _tail = Future.value();

  Future<NotificationPrefs> loadPrefs() async {
    final raw = await settings.get<Map<String, dynamic>>(notificationPrefsKey);
    return raw == null
        ? const NotificationPrefs()
        : NotificationPrefs.fromJson(raw);
  }

  Future<void> savePrefs(NotificationPrefs prefs) =>
      settings.set(notificationPrefsKey, prefs.toJson());

  /// Asks the OS for permission (the user can decline; the in-app history keeps
  /// working either way).
  Future<bool> requestPermission() async {
    await settings.set(_permissionAskedKey, true);
    return gateway.requestPermission();
  }

  /// Serialised so overlapping triggers (data change + app resume) never
  /// interleave their cancel-and-reschedule steps.
  Future<void> reconcile() {
    final run = _tail.then((_) => _reconcile()).catchError((Object _) {});
    _tail = run;
    return run;
  }

  Future<void> _reconcile() async {
    final prefs = await loadPrefs();
    final now = clock();
    final today = dateOnly(now);
    final all = await overviews.loadAll(now);
    final horizonEnd = addDays(today, reminders.horizonDays + 1);

    final targets = <ReminderTarget>[];
    final snapshots = <ProgressSnapshot>[];
    for (final o in all) {
      final c = o.challenge;
      snapshots.add(
        ProgressSnapshot(
          challengeId: c.id,
          title: c.title,
          currentStreak: o.streak.currentStreak,
          isComplete: c.target.minor > 0 && o.saved >= c.target,
        ),
      );
      if (c.status != ChallengeStatus.active) continue;
      if (c.target.minor > 0 && o.saved >= c.target) continue;
      final List<Slot> slots;
      if (planner.isBoard(c)) {
        final end = c.endDate != null && c.endDate!.isBefore(horizonEnd)
            ? c.endDate!
            : horizonEnd;
        slots = SlotBuilder.periods(c.frequency, c.startDate, end);
      } else {
        final plan = planner.planFor(c);
        slots = plan == null ? const [] : SlotBuilder.fromPlan(plan);
      }
      targets.add(
        ReminderTarget(
          challengeId: c.id,
          title: c.title,
          slots: slots,
          doneDays: contributionDays(o.entries),
          pausedRanges: PauseHistory.ranges(c.config, today),
        ),
      );
    }

    final plan = reminders.plan(now: now, prefs: prefs, targets: targets);
    if (plan.scheduled.isNotEmpty && prefs.enabled) {
      final asked = await settings.get<bool>(_permissionAskedKey) ?? false;
      if (!asked) await requestPermission();
    }
    await gateway.replaceScheduled(prefs.enabled ? plan.scheduled : const []);

    for (final n in plan.delivered) {
      await _log(n, delivered: n.when);
    }
    for (final e in reminders.events(
      now: now,
      prefs: prefs,
      snapshots: snapshots,
    )) {
      final isNew = await _log(e, delivered: now);
      if (isNew) await gateway.show(e);
    }
  }

  Future<bool> _log(PlannedNotification n, {required DateTime delivered}) =>
      logs.insertIfAbsent(
        NotificationLog(
          id: const Uuid().v4(),
          challengeId: n.challengeId,
          kind: n.kind,
          title: n.title,
          body: n.body,
          dedupeKey: n.dedupeKey,
          scheduledFor: n.when,
          deliveredAt: delivered,
        ),
      );

  /// Fires a harmless sample so the user can check their device settings.
  Future<bool> sendTest() async {
    if (!gateway.isSupported) return false;
    final granted = await gateway.requestPermission();
    await gateway.show(
      PlannedNotification(
        dedupeKey: 'test:${clock().millisecondsSinceEpoch}',
        kind: NotificationKind.reminder,
        title: 'Test notification',
        body: 'Reminders from Smart Savings Challenge will look like this.',
        when: clock(),
      ),
    );
    return granted;
  }
}
