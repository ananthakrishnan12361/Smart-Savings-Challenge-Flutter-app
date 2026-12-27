import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/money/money.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/calendar.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/failures.dart';
import '../../../domain/entities/savings_board.dart';
import '../../../domain/usecases/overview_usecase.dart';

class SavingsBoardScreen extends ConsumerStatefulWidget {
  const SavingsBoardScreen({super.key, this.challengeId});
  final String? challengeId;

  @override
  ConsumerState<SavingsBoardScreen> createState() => _SavingsBoardScreenState();
}

class _SavingsBoardScreenState extends ConsumerState<SavingsBoardScreen> {
  String? _selectedChallenge;
  final Set<String> _selected = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _selectedChallenge = widget.challengeId;
  }

  @override
  void didUpdateWidget(SavingsBoardScreen old) {
    super.didUpdateWidget(old);
    if (widget.challengeId != null && widget.challengeId != old.challengeId) {
      setState(() {
        _selectedChallenge = widget.challengeId;
        _selected.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(overviewsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Savings board')),
      body: SafeArea(
        child: async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: 'Could not load boards.',
            onRetry: () => ref.invalidate(overviewsProvider),
          ),
          data: (all) {
            final boards = all
                .where(
                  (o) => o.challenge.strategyType == StrategyType.numberBoard,
                )
                .toList();
            if (boards.isEmpty) {
              return EmptyState(
                icon: Icons.grid_view_rounded,
                title: 'No savings boards yet',
                message: 'Create a number-based savings challenge and tick off boxes as you save.',
                actionLabel: 'Create a board',
                onAction: () => context.push('/challenges/new'),
              );
            }
            final sel =
                boards
                    .where((o) => o.challenge.id == _selectedChallenge)
                    .firstOrNull ??
                boards.first;
            return ResponsiveBody(
              child: Column(
                children: [
                  if (boards.length > 1)
                    SizedBox(
                      height: 52,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: 6,
                        ),
                        itemCount: boards.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => ChoiceChip(
                          label: Text(boards[i].challenge.title),
                          selected: boards[i].challenge.id == sel.challenge.id,
                          onSelected: (_) => setState(() {
                            _selectedChallenge = boards[i].challenge.id;
                            _selected.clear();
                          }),
                        ),
                      ),
                    ),
                  Expanded(
                    child: _BoardView(
                      key: ValueKey(sel.challenge.id),
                      overview: sel,
                      selected: _selected,
                      busy: _busy,
                      onToggle: _toggle,
                      onConfirm: (items) => _confirm(sel, items),
                      onClear: () => setState(_selected.clear),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _toggle(String id) => setState(
    () => _selected.contains(id) ? _selected.remove(id) : _selected.add(id),
  );

  Future<void> _confirm(ChallengeOverview o, List<BoardItem> items) async {
    final chosen = items
        .where((i) => _selected.contains(i.id) && !i.isCompleted)
        .toList();
    if (chosen.isEmpty) return;
    final total = chosen.fold(
      Money.zero(o.challenge.currency),
      (s, i) => s + i.amount,
    );
    final today = dateOnly(ref.read(clockProvider)());
    final result = await showDialog<({DateTime date, String note})>(
      context: context,
      builder: (_) => _ConfirmBoxesDialog(
        total: total,
        count: chosen.length,
        today: today,
        start: o.challenge.startDate,
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final out = await ref
          .read(savingsServiceProvider)
          .completeBoxes(
            challengeId: o.challenge.id,
            boxIds: chosen.map((i) => i.id).toList(),
            on: result.date,
            kind: o.challenge.category,
            note: result.note,
          );
      if (!mounted) return;
      setState(_selected.clear);
      showMessage(
        context,
        '${total.format()} saved on ${chosen.length} box${chosen.length == 1 ? '' : 'es'}',
      );
      await celebrateOutcome(context, out);
    } on DomainFailure catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
      setState(_selected.clear);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _BoardView extends ConsumerWidget {
  const _BoardView({
    super.key,
    required this.overview,
    required this.selected,
    required this.busy,
    required this.onToggle,
    required this.onConfirm,
    required this.onClear,
  });
  final ChallengeOverview overview;
  final Set<String> selected;
  final bool busy;
  final ValueChanged<String> onToggle;
  final ValueChanged<List<BoardItem>> onConfirm;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = overview.challenge;
    final boardAsync = ref.watch(boardProvider(c.id));
    return boardAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => const ErrorView(message: 'Could not load this board.'),
      data: (board) {
        if (board == null) {
          return const EmptyState(
            icon: Icons.grid_off_rounded,
            title: 'No board',
            message: 'This challenge has no board.',
          );
        }
        final items =
            ref.watch(boardItemsProvider(board.id)).value ??
            const <BoardItem>[];
        final today = dateOnly(ref.watch(clockProvider)());
        final canSave = c.status == ChallengeStatus.active;
        final done = items
            .where((i) => i.isCompleted)
            .fold(Money.zero(c.currency), (s, i) => s + i.amount);
        final selTotal = items
            .where((i) => selected.contains(i.id))
            .fold(Money.zero(c.currency), (s, i) => s + i.amount);
        final completed = items.where((i) => i.isCompleted).length;
        // Saved money not yet matched to boxes works towards the next box.
        final creditMinor = (overview.saved.minor - done.minor).clamp(
          0,
          1 << 52,
        );
        final order =
            ref.watch(boardFillOrderProvider).value ??
            BoardFillOrder.smallestFirst;
        final pendingInOrder = items.where((i) => !i.isCompleted).toList()
          ..sort((a, b) {
            final d = order == BoardFillOrder.smallestFirst
                ? a.amount.minor.compareTo(b.amount.minor)
                : b.amount.minor.compareTo(a.amount.minor);
            return d != 0 ? d : a.sequence.compareTo(b.sequence);
          });
        final nextBox = creditMinor > 0 ? pendingInOrder.firstOrNull : null;

        return Column(
          children: [
            _Summary(
              title: c.title,
              target: board.target,
              done: done,
              completed: completed,
              pending: items.length - completed,
              onOpen: () => context.push('/challenge/${c.id}'),
            ),
            if (!canSave)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Text(
                  c.status == ChallengeStatus.paused
                      ? 'This challenge is paused. Resume it to save.'
                      : 'This challenge is ${statusWord(c.status)}.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (nextBox != null)
              _CreditBanner(
                credit: Money(creditMinor, c.currency),
                next: nextBox,
              ),
            const _Legend(),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 76,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.1,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final item = items[i];
                  return _BoxTile(
                    partial: item.id == nextBox?.id
                        ? (creditMinor / item.amount.minor).clamp(0.0, 1.0)
                        : 0,
                    item: item,
                    selected: selected.contains(item.id),
                    overdue:
                        !item.isCompleted &&
                        item.dueDate != null &&
                        item.dueDate!.isBefore(today),
                    onTap: () {
                      if (item.isCompleted) {
                        showMessage(
                          context,
                          '${item.amount.format()} already saved. Undo it from Transaction history.',
                        );
                      } else if (canSave) {
                        onToggle(item.id);
                      }
                    },
                  );
                },
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: selected.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : Container(
                      margin: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.xs,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusLg,
                        ),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary
                              .withValues(alpha: 0.4),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Clear selection',
                            onPressed: busy ? null : () => onClear(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: busy ? null : () => onConfirm(items),
                              icon: const Icon(Icons.check_circle_rounded),
                              label: Text(
                                'Review ${selected.length} box${selected.length == 1 ? '' : 'es'} • ${selTotal.format()}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  String statusWord(ChallengeStatus s) => s.name;
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.title,
    required this.target,
    required this.done,
    required this.completed,
    required this.pending,
    required this.onOpen,
  });
  final String title;
  final Money target, done;
  final int completed, pending;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final pct = done.percentOf(target);
    final t = Theme.of(context).textTheme;
    Widget fact(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t.labelSmall?.copyWith(color: Colors.white60)),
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
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: t.titleMedium?.copyWith(color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${pct.toStringAsFixed(1)}%',
                  style: t.labelLarge?.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                onPressed: onOpen,
                icon: const Icon(
                  Icons.open_in_new_rounded,
                  color: Colors.white70,
                  size: 20,
                ),
                tooltip: 'Challenge details',
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: (pct / 100).clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: v,
                      minHeight: 8,
                      backgroundColor: Colors.white24,
                      color: AppColors.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    fact('Saved', done.format(compact: true)),
                    fact('Target', target.format(compact: true)),
                    fact('Remaining', (target - done).format(compact: true)),
                    fact('Boxes', '$completed / ${completed + pending}'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    Widget dot(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: t.textTheme.labelSmall?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      child: Wrap(
        spacing: 14,
        children: [
          dot(AppColors.success, 'Saved'),
          dot(t.colorScheme.primary, 'Selected'),
          dot(AppColors.danger, 'Overdue'),
          dot(t.colorScheme.outlineVariant, 'Pending'),
        ],
      ),
    );
  }
}

class _BoxTile extends StatelessWidget {
  const _BoxTile({
    required this.item,
    required this.selected,
    required this.overdue,
    required this.onTap,
    this.partial = 0,
  });
  final BoardItem item;
  final double partial;
  final bool selected, overdue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final done = item.isCompleted;
    final Color bg, fg;
    BorderSide border = BorderSide(
      color: t.colorScheme.outlineVariant.withValues(alpha: 0.5),
    );
    if (done) {
      bg = AppColors.success;
      fg = Colors.white;
      border = BorderSide.none;
    } else if (selected) {
      bg = t.colorScheme.primary;
      fg = t.colorScheme.onPrimary;
      border = BorderSide.none;
    } else if (overdue) {
      bg = AppColors.danger.withValues(alpha: 0.12);
      fg = AppColors.danger;
      border = const BorderSide(color: AppColors.danger, width: 1.2);
    } else {
      bg = t.colorScheme.surface;
      fg = t.colorScheme.onSurface;
    }
    return Semantics(
      label:
          '${item.amount.format()} box, ${done
              ? 'completed'
              : selected
              ? 'selected'
              : overdue
              ? 'overdue'
              : 'pending'}',
      button: true,
      child: AnimatedScale(
        scale: selected ? 0.94 : 1,
        duration: const Duration(milliseconds: 150),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.fromBorderSide(border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (partial > 0 && !done)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: partial),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => FractionallySizedBox(
                            heightFactor: v,
                            widthFactor: 1,
                            child: ColoredBox(
                              color: AppColors.success.withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (done)
                      const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 16,
                      )
                    else if (selected)
                      Icon(Icons.check_circle_rounded, color: fg, size: 14),
                    Text(
                      item.amount.format(compact: item.amount.minor >= 1000000),
                      style: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CreditBanner extends StatelessWidget {
  const _CreditBanner({required this.credit, required this.next});
  final Money credit;
  final BoardItem next;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final need = next.amount - credit;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        0,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.hourglass_bottom_rounded, color: AppColors.success),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${credit.format()} of ${next.amount.format()} saved towards the next box. '
              'Add ${need.format()} more to fill it.',
              style: t.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmBoxesDialog extends StatefulWidget {
  const _ConfirmBoxesDialog({
    required this.total,
    required this.count,
    required this.today,
    required this.start,
  });
  final Money total;
  final int count;
  final DateTime today, start;
  @override
  State<_ConfirmBoxesDialog> createState() => _ConfirmBoxesDialogState();
}

class _ConfirmBoxesDialogState extends State<_ConfirmBoxesDialog> {
  late DateTime _date = widget.today;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm your savings'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.total.format(),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text('${widget.count} box${widget.count == 1 ? '' : 'es'}'),
          const SizedBox(height: 12),
          const Text(
            'Only confirm if you have really set this money aside. The app does not move money.',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(relativeDay(_date, widget.today)),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: widget.start,
                lastDate: widget.today,
              );
              if (d != null) setState(() => _date = dateOnly(d));
            },
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Not yet'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: () =>
              Navigator.pop(context, (date: _date, note: _note.text.trim())),
          child: const Text('Yes, I saved it'),
        ),
      ],
    );
  }
}
