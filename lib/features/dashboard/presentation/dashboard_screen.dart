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
import '../../../core/widgets/stat_chip.dart';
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
        const SizedBox(height: AppSpacing.lg),
        const _QuickActions(),
        const SizedBox(height: AppSpacing.xl),
        _TodayCard(s: s),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: StatChip(
                icon: Icons.local_fire_department_rounded,
                value: '${s.currentStreak} days',
                label: 'Current streak • best ${s.longestStreak}',
                color: AppColors.warning,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: StatChip(
                icon: Icons.flag_rounded,
                value: '${s.activeGoals}',
                label: 'Active goals',
                color: AppColors.success,
              ),
            ),
          ],
        ),
        if (s.missedCount > 0) ...[
          const SizedBox(height: AppSpacing.md),
          _MissedBanner(count: s.missedCount),
        ],
        const SizedBox(height: AppSpacing.xl),
        const SectionHeader(title: 'Upcoming reminders'),
        const SizedBox(height: AppSpacing.sm),
        if (s.reminders.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Nothing due. Enjoy the calm.'),
          ),
        ...s.reminders.map((r) => _ReminderTile(r: r)),
        const SizedBox(height: AppSpacing.xl),
        const SectionHeader(title: 'Recent savings'),
        const SizedBox(height: AppSpacing.sm),
        if (s.recent.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Your confirmed savings will appear here.'),
          ),
        ...s.recent.map((t) => _TxTile(t: t)),
        const BannerAdSlot(screen: AdScreen.dashboard),
      ],
    );
  }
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

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.s});
  final DashboardSummary s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const onHero = Colors.white;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Row(
        children: [
          ProgressRing(
            percent: s.percent,
            size: 128,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${s.percent.toStringAsFixed(1)}%',
                  style: t.titleLarge?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'saved',
                  style: t.bodySmall?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total saved',
                  style: t.bodySmall?.copyWith(color: Colors.white70),
                ),
                AnimatedMoneyText(
                  value: s.totalSaved,
                  style: t.headlineSmall?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _HeroLine(label: 'Target', value: s.totalTarget.format()),
                const SizedBox(height: 4),
                _HeroLine(label: 'Remaining', value: s.remaining.format()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroLine extends StatelessWidget {
  const _HeroLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Text(label, style: t.bodySmall?.copyWith(color: Colors.white70)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.bodyMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, VoidCallback)>[
      (
        Icons.add_circle_rounded,
        'Add\nsavings',
        () => showAddSavingsSheet(context),
      ),
      (
        Icons.flag_circle_rounded,
        'New\nchallenge',
        () => context.push('/challenges/new'),
      ),
      (Icons.grid_view_rounded, 'Savings\nboard', () => context.go('/board')),
      (
        Icons.insights_rounded,
        'View\nanalytics',
        () => context.go('/analytics'),
      ),
    ];
    return Row(
      children: [
        for (final (i, it) in items.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpacing.md),
          Expanded(
            child: _ActionTile(icon: it.$1, label: it.$2, onTap: it.$3),
          ),
        ],
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.md,
            horizontal: 4,
          ),
          child: Column(
            children: [
              Icon(icon, size: 28, color: t.colorScheme.primary),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: t.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.s});
  final DashboardSummary s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (s.todayTarget.minor == 0) {
      // Board-style challenges have no daily target: just show what was saved today.
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              const Icon(Icons.today_rounded),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text('Saved today', style: t.textTheme.titleMedium),
              ),
              Text(
                s.todayDone.format(),
                style: t.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final p = s.todayTarget.minor == 0
        ? 0.0
        : (s.todayDone.minor / s.todayTarget.minor).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text("Today's goal", style: t.textTheme.titleMedium),
                ),
                Flexible(
                  child: Text(
                    '${s.todayDone.format()} / ${s.todayTarget.format()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: p),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: v, minHeight: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissedBanner extends StatelessWidget {
  const _MissedBanner({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_rounded, color: AppColors.danger),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              '$count missed contributions. You can catch up anytime.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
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
      contentPadding: EdgeInsets.zero,
      leading: const CircleAvatar(child: Icon(Icons.alarm_rounded)),
      title: Text(r.title),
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
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: (inv ? AppColors.gold : AppColors.success).withValues(
          alpha: 0.18,
        ),
        child: Icon(
          inv ? Icons.trending_up_rounded : Icons.savings_rounded,
          color: inv ? AppColors.warning : AppColors.success,
        ),
      ),
      title: Text(t.title),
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
