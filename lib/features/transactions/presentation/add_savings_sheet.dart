import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/money/money.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/calendar.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/celebration.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/money_field.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/failures.dart';
import '../../../domain/usecases/overview_usecase.dart';

/// Bottom sheet to record a free-amount contribution. Nothing is saved until
/// the user presses the explicit confirm button.
Future<void> showAddSavingsSheet(BuildContext context, {String? challengeId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => AddSavingsSheet(initialChallengeId: challengeId),
  );
}

class AddSavingsSheet extends ConsumerStatefulWidget {
  const AddSavingsSheet({super.key, this.initialChallengeId});
  final String? initialChallengeId;

  @override
  ConsumerState<AddSavingsSheet> createState() => _AddSavingsSheetState();
}

class _AddSavingsSheetState extends ConsumerState<AddSavingsSheet> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _challengeId;
  late DateTime _date;
  EntryKind? _kind;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _challengeId = widget.initialChallengeId;
    _date = dateOnly(ref.read(clockProvider)());
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit(ChallengeOverview o) async {
    if (!_form.currentState!.validate()) return;
    final c = o.challenge;
    final amount = parseMoney(_amount.text, c.currency)!;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final out = await ref
          .read(savingsServiceProvider)
          .confirm(
            challengeId: c.id,
            amount: amount,
            on: _date,
            kind: _kind ?? c.category,
            note: _note.text.trim(),
          );
      nav.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('${amount.format()} recorded'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      if (nav.mounted) await celebrateOutcome(nav.context, out);
    } on DomainFailure catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(activeOverviewsProvider);
    final today = dateOnly(ref.watch(clockProvider)());
    final t = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: async.when(
        loading: () => const SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => const SizedBox(
          height: 160,
          child: Center(child: Text('Could not load challenges')),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const SizedBox(
              height: 160,
              child: Center(child: Text('Create a challenge first.')),
            );
          }
          final sel =
              list.where((o) => o.challenge.id == _challengeId).firstOrNull ??
              list.first;
          return Form(
            key: _form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Add savings', style: t.textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Record money you have already set aside. This app does not move money.',
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: sel.challenge.id,
                    decoration: const InputDecoration(labelText: 'Challenge'),
                    items: [
                      for (final o in list)
                        DropdownMenuItem(
                          value: o.challenge.id,
                          child: Text(o.challenge.title),
                        ),
                    ],
                    onChanged: (v) => setState(() => _challengeId = v),
                  ),
                  const SizedBox(height: 12),
                  MoneyField(
                    controller: _amount,
                    currency: sel.challenge.currency,
                    label: 'Amount',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                          ),
                          label: Text(relativeDay(_date, today)),
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: sel.challenge.startDate,
                              lastDate: today,
                            );
                            if (d != null) setState(() => _date = dateOnly(d));
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SegmentedButton<EntryKind>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: EntryKind.savings,
                              label: Text('Savings'),
                            ),
                            ButtonSegment(
                              value: EntryKind.investment,
                              label: Text('Invest'),
                            ),
                          ],
                          selected: {_kind ?? sel.challenge.category},
                          onSelectionChanged: (s) =>
                              setState(() => _kind = s.first),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _note,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _submit(sel),
                    icon: const Icon(Icons.check_circle_rounded),
                    label: const Text('Confirm I saved this'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
