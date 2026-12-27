import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/animated_money_text.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../core/providers/notification_providers.dart';
import '../../../ads/ads_config.dart';
import '../../../ads/banner_ad_slot.dart';
import '../../transactions/presentation/add_savings_sheet.dart';
import '../application/dashboard_providers.dart';
import '../application/dashboard_summary.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    return Scaffold(
      body: SafeArea(
        child: summary.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: 'Could not load your dashboard.',
            onRetry: () => ref.invalidate(dashboardSummaryProvider),
          ),
          data: (s) => s == null
              ? EmptyState(
                  icon: Icons.savings_rounded,
                  title: 'Start your first challenge',
                  message: 'Pick a strategy, set a target and watch your savings grow one confirmed step at a time.',
                  actionLabel: 'Create challenge',
                  onAction: () => context.push('/challenges/new'),
                )
              : ResponsiveBody(child: _Content(s: s)),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.s});
  final DashboardSummary s;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        const _Greeting(),
        const SizedBox(height: AppSpacing.lg),
        _HeroCard(s: s),
        const SizedBox(height: AppSpacing.md),
        const _QuickActions(),
        const SizedBox(height: AppSpacing.lg),
        StatStrip(
          items: [
            StatStripItem(
              icon: Icons.local_fire_department_rounded,
              value: '${s.currentStreak}',
              label: 'Day streak',
              color: AppColors.warning,
            ),
            StatStripItem(
              icon: Icons.flag_rounded,
              value: '${s.activeGoals}',
              label: 'Active goals',
              color: AppColors.success,
            ),
            StatStripItem(
              icon: Icons.schedule_rounded,
              value: '${s.missedCount}',
              label: 'Missed',
              color: s.missedCount > 0
                  ? AppColors.danger
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
        if (s.missedCount > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          _MissedHint(count: s.missedCount),
        ],
        const SizedBox(height: AppSpacing.xl),
        const SectionHeader(title: 'Upcoming reminders'),
        const SizedBox(height: AppSpacing.sm),
        if (s.reminders.isEmpty)
          const _EmptyLine('Nothing due. Enjoy the calm.')
        else
          GroupedCard(
            children: [for (final r in s.reminders) _ReminderTile(r: r)],
          ),
        const SizedBox(height: AppSpacing.xl),
        const SectionHeader(title: 'Recent savings'),
        const SizedBox(height: AppSpacing.sm),
        if (s.recent.isEmpty)
          const _EmptyLine('Your confirmed savings will appear here.')
        else
          GroupedCard(children: [for (final t in s.recent) _TxTile(t: t)]),
        const BannerAdSlot(screen: AdScreen.dashboard),
      ],
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

class _Greeting extends ConsumerWidget {
  const _Greeting();

  String get _hello {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _hello,
                style: t.textTheme.bodyMedium?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
              Text('Keep saving', style: t.textTheme.headlineMedium),
            ],
          ),
        ),
        IconButton.filledTonal(
          onPressed: () => context.push('/notifications'),
          tooltip: 'Notifications',
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text('$unread'),
            child: const Icon(Icons.notifications_none_rounded),
          ),
        ),
      ],
    );
  }
}

/// Hero: total saved, progress ring, today's progress and the main action.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.s});
  final DashboardSummary s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const onHero = Colors.white;
    final hasDaily = s.todayTarget.minor > 0;
    final todayP = hasDaily
        ? (s.todayDone.minor / s.todayTarget.minor).clamp(0.0, 1.0)
        : 0.0;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total saved',
                      style: t.bodySmall?.copyWith(color: Colors.white70),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedMoneyText(
                        value: s.totalSaved,
                        whole: true,
                        style: t.displaySmall?.copyWith(
                          color: onHero,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'of ${s.totalTarget.whole.format()} • ${s.remaining.whole.format()} to go',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              ProgressRing(
                percent: s.percent,
                size: 84,
                strokeWidth: 9,
                child: Text(
                  '${s.percent.toStringAsFixed(0)}%',
                  style: t.titleMedium?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasDaily ? "Today's goal" : 'Saved today',
                        style: t.labelMedium?.copyWith(color: Colors.white70),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasDaily
                            ? '${s.todayDone.format()} / ${s.todayTarget.format()}'
                            : s.todayDone.format(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall?.copyWith(
                          color: onHero,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (hasDaily) ...[
                        const SizedBox(height: 8),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: todayP),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: v,
                              minHeight: 6,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation(
                                AppColors.accent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primaryDark,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () => showAddSavingsSheet(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, VoidCallback)>[
      (
        Icons.flag_circle_rounded,
        'New challenge',
        () => context.push('/challenges/new'),
      ),
      (Icons.grid_view_rounded, 'Savings board', () => context.go('/board')),
      (
        Icons.insights_rounded,
        'View analytics',
        () => context.go('/analytics'),
      ),
    ];
    return Row(
      children: [
        for (final (i, it) in items.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                shape: const StadiumBorder(),
              ),
              onPressed: it.$3,
              icon: Icon(it.$1, size: 18),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(it.$2, maxLines: 1),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MissedHint extends StatelessWidget {
  const _MissedHint({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        '$count missed contribution${count == 1 ? '' : 's'}. You can catch up anytime.',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.r});
  final ReminderItem r;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const IconBadge(
        icon: Icons.alarm_rounded,
        color: AppColors.primary,
      ),
      title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(r.when),
      trailing: r.amount == null
          ? null
          : Text(
              r.amount!.format(),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
    );
  }
}

class _TxTile extends StatelessWidget {
  const _TxTile({required this.t});
  final RecentTx t;

  @override
  Widget build(BuildContext context) {
    final inv = t.kind == TxKind.investment;
    return ListTile(
      leading: IconBadge(
        icon: inv ? Icons.trending_up_rounded : Icons.savings_rounded,
        color: inv ? AppColors.warning : AppColors.success,
      ),
      title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${inv ? 'Investment' : 'Savings'} • ${DateFormat.MMMd().format(t.date)}',
      ),
      trailing: Text(
        '+${t.amount.format()}',
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.success,
        ),
      ),
    );
  }
}
