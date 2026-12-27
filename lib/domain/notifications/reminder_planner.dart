import 'package:equatable/equatable.dart';

import '../../core/utils/calendar.dart';
import '../../core/utils/date_key.dart';
import '../engines/slot.dart';
import '../engines/streak_engine.dart';
import '../entities/notification.dart';

/// What the planner needs to know about one active challenge.
class ReminderTarget extends Equatable {
  const ReminderTarget({
    required this.challengeId,
    required this.title,
    required this.slots,
    required this.doneDays,
    this.pausedRanges = const [],
  });

  final String challengeId;
  final String title;

  /// Every slot (past, current and upcoming) in which one contribution is due.
  final List<Slot> slots;

  /// Days with a positive net confirmed contribution.
  final Set<DateTime> doneDays;
  final List<DateRange> pausedRanges;

  @override
  List<Object?> get props => [
    challengeId,
    title,
    slots,
    doneDays,
    pausedRanges,
  ];
}

class ProgressSnapshot extends Equatable {
  const ProgressSnapshot({
    required this.challengeId,
    required this.title,
    required this.currentStreak,
    required this.isComplete,
  });
  final String challengeId;
  final String title;
  final int currentStreak;
  final bool isComplete;
  @override
  List<Object?> get props => [challengeId, title, currentStreak, isComplete];
}

class ReminderPlan extends Equatable {
  const ReminderPlan({this.scheduled = const [], this.delivered = const []});

  /// Future notifications to hand to the OS scheduler, earliest first.
  final List<PlannedNotification> scheduled;

  /// Recent reminders / missed notices whose time has already passed and whose
  /// slot is still unmet. They are written to the in-app history.
  final List<PlannedNotification> delivered;

  @override
  List<Object?> get props => [scheduled, delivered];
}

/// Pure, deterministic notification planning. No clocks, no I/O: everything
/// is derived from the inputs, so the schedule can be rebuilt at any time and
/// is trivially testable. Notifications never claim any money moved; they only
/// ask the user to record a contribution they made themselves.
class ReminderPlanner {
  const ReminderPlanner({
    this.horizonDays = 14,
    this.maxScheduled = 50,
    this.lookbackDays = 3,
  });

  /// How far ahead reminders are scheduled with the OS.
  final int horizonDays;

  /// Cap on pending OS alarms (Android limits how many apps may hold).
  final int maxScheduled;

  /// How far back unmet slots are still written to the history.
  final int lookbackDays;

  static const _weekdayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  ReminderPlan plan({
    required DateTime now,
    required NotificationPrefs prefs,
    required List<ReminderTarget> targets,
  }) {
    if (!prefs.enabled) return const ReminderPlan();
    final today = dateOnly(now);
    final lastDay = addDays(today, horizonDays - 1);
    final oldest = addDays(today, -lookbackDays);
    final scheduled = <PlannedNotification>[];
    final delivered = <PlannedNotification>[];

    for (final t in targets) {
      bool paused(DateTime d) => t.pausedRanges.any((r) => r.contains(d));
      for (final slot in t.slots) {
        if (t.doneDays.any(slot.contains)) continue;
        if (eachDay(slot.start, slot.end).every(paused)) continue;

        // Reminders: on the slot's last day (and first day for multi-day slots).
        final days = <DateTime>{slot.start, slot.end};
        for (final day in days) {
          if (day.isBefore(oldest) || day.isAfter(lastDay)) continue;
          if (paused(day) || !prefs.weekdays.contains(day.weekday)) continue;
          final when = _at(day, prefs.reminderMinutes);
          final n = PlannedNotification(
            dedupeKey: 'reminder:${t.challengeId}:${toDateKey(day)}',
            kind: NotificationKind.reminder,
            challengeId: t.challengeId,
            title: 'Time to save: ${t.title}',
            body: _reminderBody(slot, day),
            when: when,
          );
          (when.isAfter(now) ? scheduled : delivered).add(n);
        }

        // Missed notice: the morning after the slot closes without a contribution.
        if (prefs.missedEnabled) {
          final missedDay = addDays(slot.end, 1);
          if (missedDay.isAfter(addDays(lastDay, 1)) ||
              slot.end.isBefore(oldest)) {
            continue;
          }
          final when = _at(missedDay, prefs.missedMinutes);
          final n = PlannedNotification(
            dedupeKey: 'missed:${t.challengeId}:${toDateKey(slot.end)}',
            kind: NotificationKind.missed,
            challengeId: t.challengeId,
            title: 'Missed: ${t.title}',
            body: _missedBody(slot),
            when: when,
          );
          (when.isAfter(now) ? scheduled : delivered).add(n);
        }
      }
    }
    scheduled.sort((a, b) => a.when.compareTo(b.when));
    delivered.sort((a, b) => a.when.compareTo(b.when));
    return ReminderPlan(
      scheduled: scheduled.take(maxScheduled).toList(),
      delivered: delivered,
    );
  }

  /// One-off celebrations: the highest streak milestone reached, and goal
  /// completion. Dedupe keys make each fire only once, ever.
  List<PlannedNotification> events({
    required DateTime now,
    required NotificationPrefs prefs,
    required List<ProgressSnapshot> snapshots,
  }) {
    if (!prefs.enabled) return const [];
    final out = <PlannedNotification>[];
    for (final s in snapshots) {
      if (prefs.completionEnabled && s.isComplete) {
        out.add(
          PlannedNotification(
            dedupeKey: 'completed:${s.challengeId}',
            kind: NotificationKind.completed,
            challengeId: s.challengeId,
            title: 'Goal reached: ${s.title}',
            body: 'You have recorded savings equal to your target. Well done!',
            when: now,
          ),
        );
      }
      final reached = StreakEngine.reachedMilestones(s.currentStreak);
      if (prefs.milestoneEnabled && reached.isNotEmpty) {
        final m = reached.last;
        out.add(
          PlannedNotification(
            dedupeKey: 'milestone:${s.challengeId}:$m',
            kind: NotificationKind.milestone,
            challengeId: s.challengeId,
            title: '$m-contribution streak!',
            body: '${s.title}: you have kept your schedule $m times in a row.',
            when: now,
          ),
        );
      }
    }
    return out;
  }

  static DateTime _at(DateTime day, int minutes) =>
      DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);

  static String _reminderBody(Slot slot, DateTime day) {
    const tail = 'Once you have set the money aside, confirm it in the app.';
    if (slot.start == slot.end) return 'Your contribution is due today. $tail';
    if (day == slot.end) {
      return 'This period closes today and has no contribution yet. $tail';
    }
    return 'A contribution is open until ${toDateKey(slot.end)}. $tail';
  }

  static String _missedBody(Slot slot) {
    final when = slot.start == slot.end
        ? _weekdayNames[slot.end.weekday - 1]
        : 'the period ending ${toDateKey(slot.end)}';
    return 'No contribution was recorded for $when. You can still log it or '
        'simply carry on; your plan stays intact.';
  }
}
