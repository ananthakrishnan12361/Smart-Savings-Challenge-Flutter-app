import '../../../core/money/money.dart';

enum TxKind { savings, investment }

class RecentTx {
  const RecentTx({required this.title, required this.amount, required this.date, required this.kind});
  final String title;
  final Money amount;
  final DateTime date;
  final TxKind kind;
}

class ReminderItem {
  const ReminderItem({required this.title, required this.when, required this.amount});
  final String title;
  final String when;
  final Money amount;
}

/// View-model for the dashboard. In Phase 5 this will be computed from the
/// repositories by a use case; the UI does not change.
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
}
