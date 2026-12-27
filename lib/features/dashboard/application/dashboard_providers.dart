import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/providers/preferences.dart';
import 'dashboard_summary.dart';

/// Real dashboard data. `null` means there are no challenges yet (empty state).
final dashboardSummaryProvider = Provider<AsyncValue<DashboardSummary?>>((ref) {
  final overviews = ref.watch(overviewsProvider);
  final recent = ref.watch(recentEntriesProvider);
  final primary = ref.watch(defaultCurrencyProvider);
  final clock = ref.watch(clockProvider);
  return overviews.whenData((list) {
    if (list.isEmpty) return null;
    return DashboardSummary.build(
      overviews: list,
      recent: recent.value ?? const [],
      primary: primary,
      now: clock(),
    );
  });
});
