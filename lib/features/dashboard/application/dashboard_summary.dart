import '../../../core/money/currency.dart';
import '../../../core/money/money.dart';
import '../../../core/utils/calendar.dart';
import '../../../core/utils/format.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/ledger_entry.dart';
import '../../../domain/usecases/overview_usecase.dart';

enum TxKind { savings, investment }

class RecentTx {
  const RecentTx({
    required this.title,
    required this.amount,
    required this.date,
    required this.kind,
  });
  final String title;
  final Money amount;
  final DateTime date;
  final TxKind kind;
}

class ReminderItem {
  const ReminderItem({
    required this.title,
    required this.when,
    required this.amount,
  });
  final String title;
  final String when;
  final Money? amount;
}

/// View-model for the dashboard, computed from challenge overviews.
class DashboardSummary {
  const DashboardSummary({
    required this.totalTarget,
    required this.totalSaved,
    required this.activeGoals,
    required this.todayTarget,
    required this.todayDone,
    required this.currentStreak,
    required this.longestStreak,
    required this.missedCount,
    required this.reminders,
    required this.recent,
  });

  final Money totalTarget;
  final Money totalSaved;
  final int activeGoals;
  final Money todayTarget;
  final Money todayDone;
  final int currentStreak;
  final int longestStreak;
  final int missedCount;
  final List<ReminderItem> reminders;
  final List<RecentTx> recent;

  Money get remaining => totalTarget - totalSaved;
  double get percent => totalSaved.percentOf(totalTarget);

  /// Builds the dashboard from real data. Only active challenges in
  /// [primary] currency are summed so different currencies are never mixed.
  static DashboardSummary build({
    required List<ChallengeOverview> overviews,
    required List<LedgerEntry> recent,
    required Currency primary,
    required DateTime now,
  }) {
    final today = dateOnly(now);
    final active = overviews
        .where(
          (o) =>
              o.challenge.status == ChallengeStatus.active &&
              o.challenge.currency.code == primary.code,
        )
        .toList();
    var target = Money.zero(primary),
        saved = Money.zero(primary),
        todayTarget = Money.zero(primary),
        todayDone = Money.zero(primary);
    var current = 0, longest = 0, missed = 0;
    final reminders = <(DateTime, ReminderItem)>[];
    for (final o in active) {
      target += o.challenge.target;
      saved += o.saved;
      todayTarget += o.todayTarget;
      todayDone += o.todayDone;
      if (o.streak.currentStreak > current) current = o.streak.currentStreak;
      if (o.streak.longestStreak > longest) longest = o.streak.longestStreak;
      missed += o.streak.missedCount;
      if (o.nextDue != null) {
        reminders.add((
          o.nextDue!,
          ReminderItem(
            title: o.challenge.title,
            when: relativeDay(o.nextDue!, today),
            amount: o.nextDueAmount,
          ),
        ));
      } else if (o.streak.pendingSlot != null) {
        final end = o.streak.pendingSlot!.end;
        reminders.add((
          end,
          ReminderItem(
            title: o.challenge.title,
            when: 'Save by ${formatDay(end)}',
            amount: null,
          ),
        ));
      }
    }
    reminders.sort((a, b) => a.$1.compareTo(b.$1));
    final titles = {
      for (final o in overviews) o.challenge.id: o.challenge.title,
    };
    return DashboardSummary(
      totalTarget: target,
      totalSaved: saved,
      activeGoals: active.length,
      todayTarget: todayTarget,
      todayDone: todayDone,
      currentStreak: current,
      longestStreak: longest,
      missedCount: missed,
      reminders: [for (final r in reminders.take(3)) r.$2],
      recent: [
        for (final e in recent)
          RecentTx(
            title: titles[e.challengeId] ?? 'Deleted challenge',
            amount: e.amount,
            date: e.occurredOn,
            kind: e.kind == EntryKind.investment
                ? TxKind.investment
                : TxKind.savings,
          ),
      ],
    );
  }
}
