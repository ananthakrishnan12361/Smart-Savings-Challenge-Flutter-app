import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import 'dashboard_summary.dart';

/// UI-DEVELOPMENT MOCK. Replaced by a repository-backed provider in Phase 5.
/// Never ship mock data: see TRACKER.md task 5.x.
final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  await Future<void>.delayed(const Duration(milliseconds: 300));
  final now = DateTime.now();
  return DashboardSummary(
    totalTarget: Money.major(100000),
    totalSaved: Money.major(32500),
    activeGoals: 3,
    todayTarget: Money.major(500),
    todayDone: Money.major(200),
    currentStreak: 12,
    longestStreak: 21,
    missedCount: 2,
    reminders: [
      const ReminderItem(title: 'Annual Board', when: 'Today, 8:00 PM', amount: Money(30000)),
      const ReminderItem(title: 'Emergency Fund', when: 'Thu, 9:00 AM', amount: Money(50000)),
    ],
    recent: [
      RecentTx(title: 'Annual Board • Box ₹600', amount: Money.major(600), date: now, kind: TxKind.savings),
      RecentTx(title: 'Gold SIP', amount: Money.major(1000), date: now.subtract(const Duration(days: 1)), kind: TxKind.investment),
      RecentTx(title: 'Emergency Fund', amount: Money.major(500), date: now.subtract(const Duration(days: 2)), kind: TxKind.savings),
    ],
  );
});
