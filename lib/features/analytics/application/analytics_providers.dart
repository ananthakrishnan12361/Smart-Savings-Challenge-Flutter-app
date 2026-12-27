import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/currency.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/providers/preferences.dart';
import '../../../core/utils/calendar.dart';
import '../../../domain/engines/analytics_engine.dart';
import '../../../domain/usecases/analytics_inputs.dart';

enum AnalyticsPreset {
  d7('7 days', 7),
  d30('30 days', 30),
  m3('3 months', 90),
  m6('6 months', 180),
  y1('1 year', 365),
  custom('Custom', 0);

  const AnalyticsPreset(this.label, this.days);
  final String label;
  final int days;
}

class AnalyticsFilter {
  const AnalyticsFilter(this.preset, {this.customFrom, this.customTo});
  final AnalyticsPreset preset;
  final DateTime? customFrom;
  final DateTime? customTo;

  (DateTime, DateTime) range(DateTime today) {
    final t = dateOnly(today);
    if (preset == AnalyticsPreset.custom &&
        customFrom != null &&
        customTo != null) {
      return (dateOnly(customFrom!), dateOnly(customTo!));
    }
    final days = preset == AnalyticsPreset.custom ? 30 : preset.days;
    return (addDays(t, -(days - 1)), t);
  }
}

class AnalyticsFilterNotifier extends Notifier<AnalyticsFilter> {
  @override
  AnalyticsFilter build() => const AnalyticsFilter(AnalyticsPreset.d30);
  void preset(AnalyticsPreset p) => state = AnalyticsFilter(p);
  void custom(DateTime from, DateTime to) => state = AnalyticsFilter(
    AnalyticsPreset.custom,
    customFrom: from,
    customTo: to,
  );
}

final analyticsFilterProvider =
    NotifierProvider<AnalyticsFilterNotifier, AnalyticsFilter>(
      AnalyticsFilterNotifier.new,
    );

class AnalyticsData {
  const AnalyticsData({
    required this.report,
    required this.currency,
    required this.challengeCount,
    required this.excludedCount,
    required this.adherencePercent,
    required this.weeklyConsistencyPercent,
    required this.bestStreak,
    required this.currentStreak,
  });
  final AnalyticsReport report;
  final Currency currency;
  final int challengeCount;

  /// Challenges in other currencies, left out because currencies are never mixed.
  final int excludedCount;

  /// Overall (not limited to the chosen range): met / due schedule slots.
  final double adherencePercent;
  final double weeklyConsistencyPercent;
  final int bestStreak;
  final int currentStreak;
}

/// Null when there are no challenges at all.
final analyticsProvider = Provider<AsyncValue<AnalyticsData?>>((ref) {
  final overviews = ref.watch(overviewsProvider);
  final filter = ref.watch(analyticsFilterProvider);
  final currency = ref.watch(defaultCurrencyProvider);
  final planner = ref.watch(plannerProvider);
  final now = ref.watch(clockProvider)();
  return overviews.whenData((all) {
    if (all.isEmpty) return null;
    final mine = [
      for (final o in all)
        if (o.challenge.currency == currency) o,
    ];
    final (from, to) = filter.range(now);
    final report = const AnalyticsEngine().compute(
      challenges: [for (final o in mine) analyticsChallengeFor(o, planner)],
      from: from,
      to: to,
      today: now,
    );
    var met = 0, due = 0, bestStreak = 0, current = 0;
    final weekly = <double>[];
    for (final o in mine) {
      met += o.streak.metSlots;
      due += o.streak.dueSlots;
      if (o.streak.longestStreak > bestStreak) {
        bestStreak = o.streak.longestStreak;
      }
      if (o.streak.currentStreak > current) current = o.streak.currentStreak;
      if (o.streak.dueSlots > 0) weekly.add(o.streak.weeklyConsistencyPercent);
    }
    return AnalyticsData(
      report: report,
      currency: currency,
      challengeCount: mine.length,
      excludedCount: all.length - mine.length,
      adherencePercent: due == 0 ? 0 : met * 100 / due,
      weeklyConsistencyPercent: weekly.isEmpty
          ? 0
          : weekly.reduce((a, b) => a + b) / weekly.length,
      bestStreak: bestStreak,
      currentStreak: current,
    );
  });
});
