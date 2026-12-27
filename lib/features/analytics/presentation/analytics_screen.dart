import '../../../ads/banner_ad_slot.dart';
import '../../../ads/ads_config.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../domain/engines/analytics_engine.dart';
import '../../challenges/presentation/widgets/challenge_card.dart';
import '../application/analytics_providers.dart';
import 'widgets/charts.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(analyticsProvider);
    return Scaffold(
      body: SafeArea(
        child: data.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: 'Could not load analytics.',
            onRetry: () => ref.invalidate(analyticsProvider),
          ),
          data: (d) => d == null
              ? EmptyState(
                  icon: Icons.insights_rounded,
                  title: 'No analytics yet',
                  message: 'Create a challenge and confirm some savings. Your charts appear here.',
                  actionLabel: 'Create challenge',
                  onAction: () => context.push('/challenges/new'),
                )
              : ResponsiveBody(child: _Content(d: d)),
        ),
      ),
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.d});
  final AnalyticsData d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = d.report;
    final c = d.currency;
    final t = Theme.of(context);
    final filter = ref.watch(analyticsFilterProvider);
    Money m(int minor) => Money(minor, c);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Text('Analytics', style: t.textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final p in AnalyticsPreset.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(p.label),
                    selected: filter.preset == p,
                    onSelected: (_) async {
                      final n = ref.read(analyticsFilterProvider.notifier);
                      if (p != AnalyticsPreset.custom) return n.preset(p);
                      final now = DateTime.now();
                      final picked = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(now.year - 5),
                        lastDate: now,
                        initialDateRange: DateTimeRange(
                          start: r.from,
                          end: r.to,
                        ),
                      );
                      if (picked != null) n.custom(picked.start, picked.end);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${DateFormat('d MMM yyyy').format(r.from)} – ${DateFormat('d MMM yyyy').format(r.to)} • ${c.code}',
          style: t.textTheme.bodySmall,
        ),
        if (d.excludedCount > 0) ...[
          const SizedBox(height: 4),
          Text(
            '${d.excludedCount} challenge${d.excludedCount == 1 ? '' : 's'} in other currencies not included. Currencies are never mixed.',
            style: t.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        _RangeHero(
          total: m(r.totalMinor).format(),
          activeDays: r.activeDays,
          days: r.days,
        ),
        const SizedBox(height: AppSpacing.md),
        StatStrip(
          items: [
            StatStripItem(
              icon: Icons.calendar_month_rounded,
              value: '${r.activeDays}/${r.days}',
              label: 'Days with savings',
              color: AppColors.success,
            ),
            StatStripItem(
              icon: Icons.trending_up_rounded,
              value: m(r.averagePerActiveDayMinor).format(compact: true),
              label: 'Avg per active day',
              color: AppColors.warning,
            ),
            StatStripItem(
              icon: Icons.emoji_events_rounded,
              value: m(r.bestDayMinor).format(compact: true),
              label: 'Best day',
              color: AppColors.gold,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        if (r.isEmpty)
          const _NoDataCard()
        else ...[
          SectionHeader(title: _barTitle(r.granularity)),
          const SizedBox(height: AppSpacing.sm),
          _ChartCard(
            footer: r.investmentMinor != 0
                ? const _Legend({
                    'Savings': AppColors.primary,
                    'Investment': AppColors.accent,
                  })
                : null,
            child: SavingsBarChart(report: r, currency: c),
          ),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: r.hasExpected ? 'Progress vs plan' : 'Progress over time',
          ),
          const SizedBox(height: AppSpacing.sm),
          _ChartCard(
            footer: _Legend({
              'Saved': AppColors.primary,
              if (r.hasExpected) 'Planned': t.colorScheme.onSurfaceVariant,
            }),
            child: ProgressLineChart(report: r, currency: c),
          ),
          if (r.byStrategy.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'By strategy'),
            const SizedBox(height: AppSpacing.sm),
            _ChartCard(
              child: DonutChart(
                currency: c,
                slices: [
                  for (final (i, e)
                      in (r.byStrategy.entries.toList()
                            ..sort((a, b) => b.value.compareTo(a.value)))
                          .indexed)
                    (
                      strategyLabel(e.key),
                      e.value,
                      _palette[i % _palette.length],
                    ),
                ],
              ),
            ),
          ],
          if (r.savingsMinor > 0 && r.investmentMinor > 0) ...[
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Savings vs investment'),
            const SizedBox(height: AppSpacing.sm),
            _ChartCard(
              child: DonutChart(
                currency: c,
                slices: [
                  ('Savings', r.savingsMinor, AppColors.primary),
                  ('Investment', r.investmentMinor, AppColors.accent),
                ],
              ),
            ),
          ] else if (r.totalMinor > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              r.investmentMinor > 0
                  ? 'All entries in this range are investments you recorded.'
                  : 'All entries in this range are savings. Mark a challenge as Investment to compare.',
              style: t.textTheme.bodySmall,
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.xl),
        const SectionHeader(title: 'Consistency (overall)'),
        const SizedBox(height: AppSpacing.sm),
        StatStrip(
          items: [
            StatStripItem(
              icon: Icons.task_alt_rounded,
              value: '${d.adherencePercent.toStringAsFixed(0)}%',
              label: 'Met on time',
              color: AppColors.success,
            ),
            StatStripItem(
              icon: Icons.view_week_rounded,
              value: '${d.weeklyConsistencyPercent.toStringAsFixed(0)}%',
              label: 'Perfect weeks',
            ),
            StatStripItem(
              icon: Icons.local_fire_department_rounded,
              value: '${d.currentStreak}',
              label: 'Streak',
              color: AppColors.warning,
            ),
            StatStripItem(
              icon: Icons.military_tech_rounded,
              value: '${d.bestStreak}',
              label: 'Best',
              color: AppColors.gold,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Figures reflect what you recorded manually. Reversed entries are netted out.',
          style: t.textTheme.bodySmall,
        ),
        const BannerAdSlot(screen: AdScreen.analytics),
      ],
    );
  }

  static String _barTitle(Granularity g) => switch (g) {
    Granularity.day => 'Daily savings',
    Granularity.week => 'Weekly savings',
    Granularity.month => 'Monthly savings',
  };

  static const _palette = [
    AppColors.primary,
    AppColors.accent,
    AppColors.warning,
    AppColors.danger,
    AppColors.gold,
    AppColors.success,
    AppColors.primaryDark,
  ];
}

class _RangeHero extends StatelessWidget {
  const _RangeHero({
    required this.total,
    required this.activeDays,
    required this.days,
  });
  final String total;
  final int activeDays, days;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = days == 0 ? 0.0 : (activeDays / days).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Saved in range',
            style: t.bodySmall?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              total,
              style: t.displaySmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: p,
              minHeight: 6,
              backgroundColor: Colors.white24,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Saved on $activeDays of $days days',
            style: t.labelMedium?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.child, this.footer});
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          child,
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend(this.items);
  final Map<String, Color> items;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    children: [
      for (final e in items.entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: e.value, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(e.key, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
    ],
  );
}

class _NoDataCard extends StatelessWidget {
  const _NoDataCard();
  @override
  Widget build(BuildContext context) => const Card(
    child: Padding(
      padding: EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Icon(Icons.bar_chart_rounded, size: 40),
          SizedBox(height: 8),
          Text('Nothing recorded in this period'),
          SizedBox(height: 4),
          Text(
            'Try a longer range, or confirm a saving to see it here.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
