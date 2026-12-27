import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/money/money.dart';
import '../../../domain/entities/failures.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/calendar.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/animated_money_text.dart';
import 'widgets/plan_board_card.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/progress_ring.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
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
      bottomNavigationBar: SafeArea(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.maxContentWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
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
                    flex: 2,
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
                      label: Text(isBoard ? 'Board' : 'History'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xl,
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
              const SizedBox(height: AppSpacing.md),
              StatStrip(
                items: [
                  StatStripItem(
                    icon: Icons.today_rounded,
                    value: o.stats.today.format(compact: true),
                    label: 'Today',
                  ),
                  StatStripItem(
                    icon: Icons.date_range_rounded,
                    value: o.stats.thisWeek.format(compact: true),
                    label: 'This week',
                  ),
                  StatStripItem(
                    icon: Icons.calendar_month_rounded,
                    value: o.stats.thisMonth.format(compact: true),
                    label: 'This month',
                  ),
                  StatStripItem(
                    icon: Icons.trending_up_rounded,
                    value: o.stats.highest.format(compact: true),
                    label: 'Highest',
                    color: AppColors.success,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _PredictionCard(o: o, today: today),
              const SizedBox(height: AppSpacing.md),
              _StreakCard(o: o),
              if (!isBoard) ...[
                const SizedBox(height: AppSpacing.md),
                PlanBoardCard(o: o),
              ],
              if (c.description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(c.description, style: t.textTheme.bodyMedium),
              ],
              if (isBoard) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton.icon(
                  onPressed: () => context.push('/challenge/${c.id}/history'),
                  icon: const Icon(Icons.history_rounded),
                  label: const Text('Transaction history'),
                ),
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
    final c = o.challenge;
    final p = o.prediction;
    final finish = p.estimatedDate == null
        ? null
        : p.basis == PredictionBasis.completed
        ? 'Done'
        : formatDate(p.estimatedDate!);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ProgressRing(
                percent: o.percent,
                size: 96,
                strokeWidth: 10,
                child: Text(
                  '${o.percent.toStringAsFixed(o.percent < 10 && o.percent > 0 ? 1 : 0)}%',
                  style: t.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            statusStyle(c.status).label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            strategyLabel(c.strategyType),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.labelMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Saved',
                      style: t.bodySmall?.copyWith(color: Colors.white70),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedMoneyText(
                        value: o.saved,
                        style: t.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              _HeroFact('Target', c.target.format()),
              _HeroFact('Remaining', o.remaining.format()),
              if (finish != null) _HeroFact('Finish', finish),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroFact extends StatelessWidget {
  const _HeroFact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.labelSmall?.copyWith(color: Colors.white60)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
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
            IconBadge(icon: icon, color: t.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.textTheme.titleSmall),
                  Text(
                    body,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (p.isBehind || o.nextDue != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (p.isBehind)
                            Pill(
                              'Behind ${p.behindBy!.format()}',
                              color: AppColors.danger,
                            ),
                          if (o.nextDue != null)
                            Pill(
                              'Next ${relativeDay(o.nextDue!, today)} • ${o.nextDueAmount!.format()}',
                              icon: Icons.event_rounded,
                            ),
                        ],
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
                const IconBadge(
                  icon: Icons.local_fire_department_rounded,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Streak', style: t.textTheme.titleMedium),
                      Text(
                        'Scheduled contributions confirmed in a row',
                        style: t.textTheme.bodySmall?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${s.currentStreak}',
                  style: t.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Pill('Best ${s.longestStreak}'),
                Pill('On schedule ${s.adherencePercent.toStringAsFixed(0)}%'),
                Pill(
                  'Weeks fully met ${s.weeklyConsistencyPercent.toStringAsFixed(0)}%',
                ),
                Pill(
                  'Missed ${s.missedCount}',
                  color: s.missedCount > 0 ? AppColors.danger : null,
                ),
              ],
            ),
            if (next != null) ...[
              const SizedBox(height: 14),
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
                  style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _Action { edit, withdraw, pause, resume, cancel, delete }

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
        if (o.saved.minor > 0)
          const PopupMenuItem(
            value: _Action.withdraw,
            child: Text('I used some savings'),
          ),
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
      case _Action.withdraw:
        await _withdraw(context, ref);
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

  Future<void> _withdraw(BuildContext context, WidgetRef ref) async {
    final c = o.challenge;
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('I used some savings'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Life happens. Record what you spent (up to ${o.saved.format()}) '
                'and start saving again whenever you are ready. Your history '
                'stays, and board boxes reopen.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount used',
                  prefixText: '${c.currency.symbol} ',
                ),
                validator: (v) {
                  final m = parseMoney(v ?? '', c.currency);
                  if (m == null || m.minor <= 0) return 'Enter an amount';
                  if (m > o.saved) {
                    return 'Only ${o.saved.format()} is saved';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Record'),
          ),
        ],
      ),
    );
    final text = ctrl.text;
    ctrl.dispose();
    if (ok != true) return;
    final amount = parseMoney(text, c.currency)!;
    try {
      await ref
          .read(savingsServiceProvider)
          .withdraw(
            challengeId: c.id,
            amount: amount,
            on: dateOnly(ref.read(clockProvider)()),
          );
      if (context.mounted) {
        showMessage(
          context,
          '${amount.format()} recorded as used. A fresh start is just one deposit away.',
        );
      }
    } on DomainFailure catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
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
