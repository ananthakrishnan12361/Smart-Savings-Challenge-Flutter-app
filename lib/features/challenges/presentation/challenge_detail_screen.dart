import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/calendar.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/animated_money_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/stat_chip.dart';
import '../../../domain/engines/goal_prediction.dart';
import '../../../domain/engines/streak_engine.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/usecases/overview_usecase.dart';
import '../../transactions/presentation/add_savings_sheet.dart';
import 'widgets/challenge_card.dart';

class ChallengeDetailScreen extends ConsumerWidget {
  const ChallengeDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(overviewProvider(id));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: const ErrorView(message: 'Could not load this challenge.'),
      ),
      data: (o) => o == null
          ? Scaffold(
              appBar: AppBar(),
              body: const EmptyState(
                icon: Icons.search_off_rounded,
                title: 'Challenge not found',
                message: 'It may have been deleted.',
              ),
            )
          : _Detail(o: o),
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.o});
  final ChallengeOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = o.challenge;
    final t = Theme.of(context);
    final today = dateOnly(ref.watch(clockProvider)());
    final isBoard = c.strategyType == StrategyType.numberBoard;
    final canAdd = c.status == ChallengeStatus.active;

    return Scaffold(
      appBar: AppBar(
        title: Text(c.title, overflow: TextOverflow.ellipsis),
        actions: [_Menu(o: o)],
      ),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            children: [
              if (c.status == ChallengeStatus.paused)
                _Banner(
                  icon: Icons.pause_circle_rounded,
                  color: AppColors.warning,
                  text: 'Paused. Days while paused are not counted as missed.',
                ),
              if (c.status == ChallengeStatus.completed)
                _Banner(
                  icon: Icons.emoji_events_rounded,
                  color: AppColors.primary,
                  text: 'Completed. You reached your target!',
                ),
              if (c.status == ChallengeStatus.cancelled)
                _Banner(
                  icon: Icons.cancel_rounded,
                  color: AppColors.danger,
                  text: 'Cancelled. History is kept.',
                ),
              _Hero(o: o),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: canAdd
                          ? () =>
                                showAddSavingsSheet(context, challengeId: c.id)
                          : null,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add savings'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: isBoard
                          ? () => context.go('/board?challenge=${c.id}')
                          : () => context.push('/challenge/${c.id}/history'),
                      icon: Icon(
                        isBoard
                            ? Icons.grid_view_rounded
                            : Icons.history_rounded,
                      ),
                      label: Text(isBoard ? 'Open board' : 'History'),
                    ),
                  ),
                ],
              ),
              if (isBoard) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => context.push('/challenge/${c.id}/history'),
                  icon: const Icon(Icons.history_rounded),
                  label: const Text('Transaction history'),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              _PredictionCard(o: o, today: today),
              const SizedBox(height: AppSpacing.md),
              _StreakCard(o: o),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: StatChip(
                      icon: Icons.today_rounded,
                      value: o.stats.today.format(),
                      label: 'Today',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatChip(
                      icon: Icons.date_range_rounded,
                      value: o.stats.thisWeek.format(),
                      label: 'This week',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatChip(
                      icon: Icons.calendar_month_rounded,
                      value: o.stats.thisMonth.format(),
                      label: 'This month',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatChip(
                      icon: Icons.trending_up_rounded,
                      value: o.stats.highest.format(),
                      label:
                          'Highest • avg ${o.stats.averageDaily.format()}/day',
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              if (c.description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(c.description, style: t.textTheme.bodyMedium),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Entries are manual records. This app does not transfer or invest money.',
                style: t.textTheme.bodySmall?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.o});
  final ChallengeOverview o;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      ),
      child: Row(
        children: [
          ProgressRing(
            percent: o.percent,
            size: 116,
            strokeWidth: 12,
            child: Text(
              '${o.percent.toStringAsFixed(o.percent < 10 && o.percent > 0 ? 1 : 0)}%',
              style: t.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusChip(o.challenge.status),
                const SizedBox(height: 8),
                Text(
                  'Saved',
                  style: t.bodySmall?.copyWith(color: Colors.white70),
                ),
                AnimatedMoneyText(
                  value: o.saved,
                  style: t.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Target ${o.challenge.target.format()}',
                  style: t.bodyMedium?.copyWith(color: Colors.white),
                ),
                Text(
                  'Remaining ${o.remaining.format()}',
                  style: t.bodyMedium?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PredictionCard extends StatelessWidget {
  const _PredictionCard({required this.o, required this.today});
  final ChallengeOverview o;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = o.prediction;
    final t = Theme.of(context);
    final (icon, title, body) = switch (p.basis) {
      PredictionBasis.completed => (
        Icons.emoji_events_rounded,
        'Goal reached',
        'You have saved your full target.',
      ),
      PredictionBasis.schedule => (
        Icons.event_available_rounded,
        'On track for ${formatDate(p.estimatedDate!)}',
        'Based on your contribution schedule.',
      ),
      PredictionBasis.pace => (
        Icons.speed_rounded,
        'Estimated finish ${formatDate(p.estimatedDate!)}',
        'Based on your recent saving pace.',
      ),
      PredictionBasis.none => (
        Icons.hourglass_empty_rounded,
        'No estimate yet',
        'Record some savings to see when you will reach your goal.',
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: t.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.textTheme.titleSmall),
                  Text(body, style: t.textTheme.bodySmall),
                  if (p.isBehind)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Behind schedule by ${p.behindBy!.format()}',
                        style: t.textTheme.bodySmall?.copyWith(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (o.nextDue != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Next: ${relativeDay(o.nextDue!, today)} • ${o.nextDueAmount!.format()}',
                        style: t.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.o});
  final ChallengeOverview o;

  @override
  Widget build(BuildContext context) {
    final s = o.streak;
    final t = Theme.of(context);
    final next = StreakEngine.nextMilestone(s.currentStreak);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Text('Streak', style: t.textTheme.titleMedium),
                const Spacer(),
                Text(
                  '${s.currentStreak}',
                  style: t.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Counts scheduled contributions you confirmed, in a row.',
              style: t.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill('Best ${s.longestStreak}'),
                _Pill('On schedule ${s.adherencePercent.toStringAsFixed(0)}%'),
                _Pill(
                  'Weeks fully met ${s.weeklyConsistencyPercent.toStringAsFixed(0)}%',
                ),
                _Pill(
                  'Missed ${s.missedCount}',
                  color: s.missedCount > 0 ? AppColors.danger : null,
                ),
              ],
            ),
            if (next != null) ...[
              const SizedBox(height: 12),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: s.currentStreak / next),
                duration: const Duration(milliseconds: 700),
                builder: (_, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: v, minHeight: 8),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${next - s.currentStreak} more to reach the $next milestone',
                style: t.textTheme.bodySmall,
              ),
            ],
            if (s.lastContributionDate != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Last contribution ${formatDate(s.lastContributionDate!)}',
                  style: t.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

enum _Action { edit, pause, resume, cancel, delete }

class _Menu extends ConsumerWidget {
  const _Menu({required this.o});
  final ChallengeOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = o.challenge.status;
    return PopupMenuButton<_Action>(
      onSelected: (a) => _run(context, ref, a),
      itemBuilder: (_) => [
        const PopupMenuItem(value: _Action.edit, child: Text('Edit details')),
        if (s == ChallengeStatus.active)
          const PopupMenuItem(value: _Action.pause, child: Text('Pause')),
        if (s == ChallengeStatus.paused)
          const PopupMenuItem(value: _Action.resume, child: Text('Resume')),
        if (s == ChallengeStatus.active || s == ChallengeStatus.paused)
          const PopupMenuItem(
            value: _Action.cancel,
            child: Text('Cancel challenge'),
          ),
        const PopupMenuItem(value: _Action.delete, child: Text('Delete')),
      ],
    );
  }

  Future<void> _run(BuildContext context, WidgetRef ref, _Action a) async {
    final service = ref.read(challengeServiceProvider);
    final id = o.challenge.id;
    switch (a) {
      case _Action.edit:
        await _edit(context, ref);
      case _Action.pause:
        await service.pause(id);
        if (context.mounted) {
          showMessage(context, 'Paused. Missed days will not be counted.');
        }
      case _Action.resume:
        await service.resume(id);
        if (context.mounted) showMessage(context, 'Resumed');
      case _Action.cancel:
        final ok = await confirmDialog(
          context,
          title: 'Cancel this challenge?',
          message: 'It stops counting streaks and reminders. Your saved history is kept and you can still view it.',
          confirmLabel: 'Cancel challenge',
          cancelLabel: 'Keep',
          destructive: true,
        );
        if (ok) await service.cancel(id);
      case _Action.delete:
        await _delete(context, ref);
    }
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final c = o.challenge;
    final title = TextEditingController(text: c.title);
    final desc = TextEditingController(text: c.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: desc,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ref
            .read(challengeServiceProvider)
            .updateDetails(c.id, title: title.text, description: desc.text);
      } catch (e) {
        if (context.mounted) showMessage(context, '$e', error: true);
      }
    }
    title.dispose();
    desc.dispose();
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final c = o.challenge;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this challenge?'),
        content: Text(
          '"${c.title}" has ${o.entries.length} recorded entr${o.entries.length == 1 ? 'y' : 'ies'} totalling ${o.saved.format()}.\n\n'
          '• Keep history: the challenge disappears from your lists, but its entries still count in your totals and analytics.\n\n'
          '• Delete everything: the challenge, its board and all its entries are permanently removed. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'keep'),
            child: const Text('Keep history'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              minimumSize: const Size(96, 44),
            ),
            onPressed: () => Navigator.pop(ctx, 'all'),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    await ref
        .read(challengeServiceProvider)
        .delete(c.id, keepHistory: choice == 'keep');
    if (context.mounted) {
      context.pop();
      showMessage(
        context,
        choice == 'keep'
            ? 'Deleted. History kept.'
            : 'Challenge and its data deleted.',
      );
    }
  }
}
