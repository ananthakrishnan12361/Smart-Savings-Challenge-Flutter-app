import '../../../ads/ads_config.dart';
import '../../../ads/banner_ad_slot.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/money/money.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/money_field.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/failures.dart';
import '../../../domain/entities/ledger_entry.dart';
import '../../../domain/usecases/overview_usecase.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key, required this.challengeId});
  final String challengeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(overviewProvider(challengeId));
    return Scaffold(
      appBar: AppBar(title: const Text('Transaction history')),
      body: SafeArea(
        child: async.when(
          loading: () => const LoadingView(),
          error: (e, _) => const ErrorView(message: 'Could not load history.'),
          data: (o) => o == null
              ? const EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Not found',
                  message: 'This challenge no longer exists.',
                )
              : ResponsiveBody(child: _Body(o: o)),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.o});
  final ChallengeOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = o.entries;
    final reversed = {
      for (final e in entries)
        if (e.reversesId != null) e.reversesId!,
    };
    if (entries.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_rounded,
        title: 'No entries yet',
        message: 'Confirmed savings will show up here.',
      );
    }
    final s = o.stats;
    final t = Theme.of(context);
    final canEdit =
        o.challenge.status == ChallengeStatus.active ||
        o.challenge.status == ChallengeStatus.completed;

    // Group entries by month, newest first (entries are already newest first).
    final groups = <String, List<LedgerEntry>>{};
    for (final e in entries) {
      groups
          .putIfAbsent(DateFormat('MMMM yyyy').format(e.occurredOn), () => [])
          .add(e);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            gradient: AppColors.heroGradient,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total recorded',
                      style: t.textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        s.total.format(),
                        style: t.textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${s.completedCount}',
                    style: t.textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'contributions',
                    style: t.textTheme.labelSmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        StatStrip(
          items: [
            StatStripItem(
              icon: Icons.calendar_month_rounded,
              value: s.thisMonth.format(compact: true),
              label: 'This month',
              color: AppColors.warning,
            ),
            StatStripItem(
              icon: Icons.show_chart_rounded,
              value: s.averageDaily.format(compact: true),
              label: 'Avg per day',
            ),
            StatStripItem(
              icon: Icons.arrow_upward_rounded,
              value: s.highest.format(compact: true),
              label: 'Highest',
              color: AppColors.success,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Today ${s.today.format()}  •  This week ${s.thisWeek.format()}',
          style: t.textTheme.bodySmall?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Confirmed entries are what you told the app you saved. Reversals keep a clear audit trail.',
          style: t.textTheme.bodySmall?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
        for (final g in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              4,
              AppSpacing.xl,
              0,
              AppSpacing.sm,
            ),
            child: Text(g.key, style: t.textTheme.titleMedium),
          ),
          GroupedCard(
            children: [
              for (final e in g.value)
                _EntryTile(
                  entry: e,
                  isReversed: reversed.contains(e.id),
                  canEdit: canEdit,
                ),
            ],
          ),
        ],
        const BannerAdSlot(screen: AdScreen.history),
      ],
    );
  }
}

class _EntryTile extends ConsumerWidget {
  const _EntryTile({
    required this.entry,
    required this.isReversed,
    required this.canEdit,
  });
  final LedgerEntry entry;
  final bool isReversed;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final isRev = entry.entryType == EntryType.reversal;
    final isUse = entry.entryType == EntryType.withdrawal;
    final label = isUse
        ? 'Used'
        : isRev
        ? 'Reversal'
        : isReversed
        ? 'Reversed'
        : entry.entryType == EntryType.correction
        ? 'Corrected'
        : 'Confirmed';
    final color = isRev || isReversed
        ? t.colorScheme.onSurfaceVariant
        : AppColors.success;
    final amountText =
        '${entry.amount.minor > 0 ? '+' : ''}${entry.amount.format()}';
    return ListTile(
      leading: IconBadge(
        icon: isRev
            ? Icons.undo_rounded
            : isUse
            ? Icons.shopping_bag_outlined
            : entry.kind == EntryKind.investment
            ? Icons.trending_up_rounded
            : Icons.savings_rounded,
        color: color,
      ),
      title: Text(
        amountText,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: color,
          decoration: isReversed ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        '$label • ${entry.kind == EntryKind.investment ? 'Investment' : 'Savings'} • ${formatDate(entry.occurredOn)}${entry.note.isEmpty ? '' : '\n${entry.note}'}',
      ),
      isThreeLine: entry.note.isNotEmpty,
      trailing: (!canEdit || isRev || isReversed)
          ? null
          : PopupMenuButton<String>(
              onSelected: (v) => v == 'reverse'
                  ? _reverse(context, ref)
                  : _correct(context, ref),
              itemBuilder: (_) => [
                if (!isUse)
                  const PopupMenuItem(
                    value: 'correct',
                    child: Text('Correct amount'),
                  ),
                const PopupMenuItem(
                  value: 'reverse',
                  child: Text('Reverse entry'),
                ),
              ],
            ),
    );
  }

  Future<void> _reverse(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(
      context,
      title: 'Reverse this entry?',
      message:
          'This adds an offsetting entry of ${Money(-entry.amount.minor, entry.amount.currency).format()}. The original stays in your history. '
          'If it completed a board box, the box becomes available again.',
      confirmLabel: 'Reverse',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(savingsServiceProvider).reverse(entry);
      if (context.mounted) showMessage(context, 'Entry reversed');
    } on DomainFailure catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
    }
  }

  Future<void> _correct(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Correct amount'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Currently ${entry.amount.format()}. We will reverse it and record the corrected amount on the same date.',
              ),
              const SizedBox(height: 12),
              MoneyField(
                controller: ctrl,
                currency: entry.amount.currency,
                label: 'Correct amount',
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
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final text = ctrl.text;
    ctrl.dispose();
    if (ok != true) return;
    try {
      await ref
          .read(savingsServiceProvider)
          .correct(entry, parseMoney(text, entry.amount.currency)!);
      if (context.mounted) showMessage(context, 'Amount corrected');
    } on DomainFailure catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
    }
  }
}
