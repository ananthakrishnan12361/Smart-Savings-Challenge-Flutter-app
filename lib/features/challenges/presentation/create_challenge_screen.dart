import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_spacing.dart';
import '../../../core/money/currency.dart';
import '../../../core/money/money.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/providers/preferences.dart';
import '../../../core/utils/calendar.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/money_field.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/responsive_body.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/failures.dart';
import '../../../domain/strategies/number_board_strategy.dart';
import '../../../domain/strategies/strategy.dart';
import '../../../domain/usecases/challenge_service.dart';

class CreateChallengeScreen extends ConsumerStatefulWidget {
  const CreateChallengeScreen({super.key});
  @override
  ConsumerState<CreateChallengeScreen> createState() =>
      _CreateChallengeScreenState();
}

class _CreateChallengeScreenState extends ConsumerState<CreateChallengeScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _c = <String, TextEditingController>{
    'target': TextEditingController(text: '100000'),
    'min': TextEditingController(text: '20'),
    'inc': TextEditingController(text: '20'),
    'max': TextEditingController(text: '2000'),
    'boxes': TextEditingController(text: '50'),
    'amount': TextEditingController(text: '100'),
    'startAmt': TextEditingController(text: '1'),
    'step': TextEditingController(text: '1'),
    'days': TextEditingController(text: '365'),
    'dom': TextEditingController(text: '5'),
    'base': TextEditingController(text: '10'),
  };

  late Currency _currency;
  EntryKind _category = EntryKind.savings;
  StrategyType _type = StrategyType.numberBoard;
  BoardAlgorithm _algo = BoardAlgorithm.linear;
  Frequency _boardFreq = Frequency.weekly;
  final Set<int> _weekdays = {1};
  bool _reverse = false, _shuffle = false, _remind = true, _busy = false;
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  late DateTime _start;
  DateTime? _end;
  final List<Map<String, dynamic>> _rules = [];

  @override
  void initState() {
    super.initState();
    _currency = ref.read(defaultCurrencyProvider);
    _start = dateOnly(ref.read(clockProvider)());
    _end = DateTime(_start.year + 1, _start.month, _start.day - 1);
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ---- input building -----------------------------------------------------
  int _minor(String key, String label, {bool required = true}) {
    final text = _c[key]!.text;
    if (text.trim().isEmpty && !required) return 0;
    final m = parseMoney(text, _currency);
    if (m == null || m.minor <= 0) {
      throw StrategyConfigException('Enter a valid $label.');
    }
    return m.minor;
  }

  int _int(String key, String label) {
    final v = int.tryParse(_c[key]!.text.trim());
    if (v == null) throw StrategyConfigException('Enter a valid $label.');
    return v;
  }

  NewChallengeInput _buildInput() {
    Map<String, dynamic> params;
    Money? target;
    DateTime? end = _end;
    switch (_type) {
      case StrategyType.numberBoard:
        target = parseMoney(_c['target']!.text, _currency);
        if (target == null || target.minor <= 0) {
          throw const StrategyConfigException('Enter a valid target amount.');
        }
        params = {'algorithm': _algo.name};
        if (_algo == BoardAlgorithm.linear) {
          params['minMinor'] = _minor('min', 'minimum amount');
          params['incrementMinor'] = _minor('inc', 'increment');
          final hasMax = _c['max']!.text.trim().isNotEmpty;
          if (hasMax) params['maxMinor'] = _minor('max', 'maximum amount');
          if (_c['boxes']!.text.trim().isNotEmpty && !hasMax) {
            params['boxCount'] = _int('boxes', 'number of boxes');
          }
        } else {
          params['boxCount'] = _int('boxes', 'number of boxes');
          if (_algo == BoardAlgorithm.ascendingFit) {
            params['minMinor'] = _minor('min', 'minimum amount');
          }
        }
        if (_shuffle) {
          params['shuffleSeed'] =
              DateTime.now().millisecondsSinceEpoch % 100000;
        }
      case StrategyType.fixedDaily:
        params = {'amountMinor': _minor('amount', 'daily amount')};
      case StrategyType.progressiveDaily:
        params = {
          'startAmountMinor': _minor('startAmt', 'starting amount'),
          'incrementMinor': _minor('step', 'increment', required: false),
          'durationDays': _int('days', 'number of days'),
        };
        end = null;
      case StrategyType.weekly:
        params = {
          'weekdays': _weekdays.toList()..sort(),
          'amountMinor': _minor('amount', 'amount'),
        };
      case StrategyType.monthly:
        params = {
          'dayOfMonth': _int('dom', 'day of month'),
          'amountMinor': _minor('amount', 'amount'),
        };
      case StrategyType.fiftyTwoWeek:
        params = {
          'baseMinor': _minor('base', 'base amount'),
          'reverse': _reverse,
        };
        end = null;
      case StrategyType.custom:
        params = {'rules': List<Map<String, dynamic>>.from(_rules)};
    }
    return NewChallengeInput(
      title: _title.text,
      description: _desc.text.trim(),
      currency: _currency,
      category: _category,
      strategyType: _type,
      params: params,
      startDate: _start,
      endDate: end,
      target: target,
      frequency: _boardFreq,
      reminderTime: _remind
          ? '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}'
          : null,
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final c = await ref.read(challengeServiceProvider).create(_buildInput());
      if (!mounted) return;
      context.pushReplacement('/challenge/${c.id}');
    } on StrategyConfigException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } on DomainFailure catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---- UI -----------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final service = ref.watch(challengeServiceProvider);
    StrategyPlan? plan;
    String? error;
    try {
      plan = service.preview(_buildInput());
    } on StrategyConfigException catch (e) {
      error = e.message;
    } on DomainFailure catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Check the values above.';
    }
    final strategy = ref.watch(strategyRegistryProvider).forType(_type);

    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('New challenge')),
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
              child: FilledButton.icon(
                onPressed: (_busy || plan == null) ? null : _save,
                icon: const Icon(Icons.flag_rounded),
                label: const Text('Create challenge'),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: [
                _Section(
                  title: 'Basics',
                  icon: Icons.edit_note_rounded,
                  children: [
                    TextFormField(
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Challenge name',
                        hintText: 'e.g. Annual savings board',
                      ),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Give your challenge a name'
                          : null,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _desc,
                      decoration: const InputDecoration(
                        labelText: 'Description (optional)',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<Currency>(
                      isExpanded: true,
                      initialValue: _currency,
                      decoration: const InputDecoration(labelText: 'Currency'),
                      items: [
                        for (final c in Currency.supported)
                          DropdownMenuItem(
                            value: c,
                            child: Text('${c.code} ${c.symbol.trim()}'),
                          ),
                      ],
                      onChanged: (v) => setState(() => _currency = v!),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<EntryKind>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: EntryKind.savings,
                            icon: Icon(Icons.savings_rounded),
                            label: Text('Savings'),
                          ),
                          ButtonSegment(
                            value: EntryKind.investment,
                            icon: Icon(Icons.trending_up_rounded),
                            label: Text('Invest'),
                          ),
                        ],
                        selected: {_category},
                        onSelectionChanged: (s) =>
                            setState(() => _category = s.first),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _Section(
                  title: 'Strategy',
                  icon: Icons.route_rounded,
                  children: [
                    LayoutBuilder(
                      builder: (context, box) {
                        final w = (box.maxWidth - AppSpacing.sm) / 2;
                        return Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final st
                                in ref.watch(strategyRegistryProvider).all)
                              SizedBox(
                                width: w,
                                child: _StrategyTile(
                                  icon: _strategyIcon(st.type),
                                  label: st.displayName,
                                  selected: _type == st.type,
                                  onTap: () => setState(() => _type = st.type),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: t.colorScheme.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSm,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 18,
                            color: t.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              strategy.description,
                              style: t.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _Section(
                  title: 'Plan',
                  icon: Icons.tune_rounded,
                  children: _strategyFields(),
                ),
                const SizedBox(height: AppSpacing.lg),
                _reminderRow(),
                const SizedBox(height: AppSpacing.lg),
                _PreviewCard(plan: plan, error: error, currency: _currency),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _strategyIcon(StrategyType t) => switch (t) {
    StrategyType.numberBoard => Icons.grid_view_rounded,
    StrategyType.fixedDaily => Icons.today_rounded,
    StrategyType.progressiveDaily => Icons.trending_up_rounded,
    StrategyType.weekly => Icons.view_week_rounded,
    StrategyType.monthly => Icons.calendar_month_rounded,
    StrategyType.fiftyTwoWeek => Icons.event_repeat_rounded,
    StrategyType.custom => Icons.tune_rounded,
  };

  Widget _money(
    String key,
    String label, {
    bool required = true,
    String? helper,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: MoneyField(
      controller: _c[key]!,
      currency: _currency,
      label: label,
      required: required,
      helper: helper,
      onChanged: () => setState(() {}),
    ),
  );

  Widget _number(String key, String label, {String? helper}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: _c[key],
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: label, helperText: helper),
      onChanged: (_) => setState(() {}),
    ),
  );

  Widget _dateTile(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onPick, {
    bool clearable = false,
  }) {
    final t = Theme.of(context);
    return Material(
      color: t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value ?? _start,
            firstDate: DateTime(2020),
            lastDate: DateTime(2100),
          );
          if (d != null) onPick(dateOnly(d));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 18,
                color: t.colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: t.textTheme.labelSmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      value == null ? 'None' : formatDate(value),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              if (clearable && value != null)
                InkWell(
                  onTap: () => onPick(null),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close_rounded, size: 18),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _datesRow({bool withEnd = true}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: withEnd
        ? Row(
            children: [
              Expanded(
                child: _dateTile(
                  'Start date',
                  _start,
                  (d) => setState(() => _start = d!),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _dateTile(
                  'End date (optional)',
                  _end,
                  (d) => setState(() => _end = d),
                  clearable: true,
                ),
              ),
            ],
          )
        : _dateTile('Start date', _start, (d) => setState(() => _start = d!)),
  );

  List<Widget> _strategyFields() {
    final startEnd = [_datesRow()];
    switch (_type) {
      case StrategyType.numberBoard:
        return [
          _money('target', 'Target amount'),
          DropdownButtonFormField<BoardAlgorithm>(
            isExpanded: true,
            initialValue: _algo,
            decoration: const InputDecoration(labelText: 'Board style'),
            items: const [
              DropdownMenuItem(
                value: BoardAlgorithm.linear,
                child: Text('Step-up (₹20, ₹40, ₹60 ...)'),
              ),
              DropdownMenuItem(
                value: BoardAlgorithm.equalSplit,
                child: Text('Equal boxes'),
              ),
              DropdownMenuItem(
                value: BoardAlgorithm.ascendingFit,
                child: Text('Growing boxes, fitted to target'),
              ),
            ],
            onChanged: (v) => setState(() => _algo = v!),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_algo == BoardAlgorithm.linear) ...[
            _money('min', 'Minimum amount'),
            _money('inc', 'Increment'),
            _money(
              'max',
              'Maximum amount',
              required: false,
              helper: 'Leave empty to use number of boxes instead',
            ),
            if (_c['max']!.text.trim().isEmpty)
              _number('boxes', 'Number of boxes'),
          ] else ...[
            _number('boxes', 'Number of boxes'),
            if (_algo == BoardAlgorithm.ascendingFit)
              _money('min', 'Minimum amount'),
          ],
          DropdownButtonFormField<Frequency>(
            isExpanded: true,
            initialValue: _boardFreq,
            decoration: const InputDecoration(
              labelText: 'I plan to save',
              helperText: 'Used for streaks and reminders',
            ),
            items: const [
              DropdownMenuItem(
                value: Frequency.daily,
                child: Text('Every day'),
              ),
              DropdownMenuItem(
                value: Frequency.weekly,
                child: Text('Every week'),
              ),
              DropdownMenuItem(
                value: Frequency.monthly,
                child: Text('Every month'),
              ),
            ],
            onChanged: (v) => setState(() => _boardFreq = v!),
          ),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Shuffle boxes'),
            subtitle: const Text('Random order makes it a surprise game'),
            value: _shuffle,
            onChanged: (v) => setState(() => _shuffle = v),
          ),
          _datesRow(),
        ];
      case StrategyType.fixedDaily:
        return [_money('amount', 'Daily amount'), ...startEnd];
      case StrategyType.progressiveDaily:
        return [
          _money('startAmt', 'Day 1 amount'),
          _money('step', 'Increase per day', required: false),
          _number('days', 'Number of days'),
          _datesRow(withEnd: false),
        ];
      case StrategyType.weekly:
        return [
          Wrap(
            spacing: 6,
            children: [
              for (var i = 1; i <= 7; i++)
                FilterChip(
                  label: Text(weekdayNames[i - 1]),
                  selected: _weekdays.contains(i),
                  onSelected: (v) => setState(
                    () => v ? _weekdays.add(i) : _weekdays.remove(i),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _money('amount', 'Amount each time'),
          ...startEnd,
        ];
      case StrategyType.monthly:
        return [
          _number(
            'dom',
            'Day of month (1-31)',
            helper: 'Short months use their last day',
          ),
          _money('amount', 'Monthly amount'),
          ...startEnd,
        ];
      case StrategyType.fiftyTwoWeek:
        return [
          _money(
            'base',
            'Base amount',
            helper: 'Week 1 saves 1x, week 52 saves 52x',
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Reverse order'),
            subtitle: const Text('Start with the biggest amount'),
            value: _reverse,
            onChanged: (v) => setState(() => _reverse = v),
          ),
          _datesRow(withEnd: false),
        ];
      case StrategyType.custom:
        return [
          for (final (i, r) in _rules.indexed)
            Card(
              child: ListTile(
                title: Text(_ruleLabel(r)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => setState(() => _rules.removeAt(i)),
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _addRule,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add rule'),
          ),
          const SizedBox(height: 12),
          ...startEnd,
        ];
    }
  }

  String _ruleLabel(Map<String, dynamic> r) {
    final amt = Money(r['amountMinor'] as int, _currency).format();
    return switch (r['kind']) {
      'weekdays' =>
        '$amt on ${((r['weekdays'] as List).cast<int>().map((d) => weekdayNames[d - 1])).join(', ')}',
      'monthDays' =>
        '$amt on day ${(r['days'] as List).join(', ')} of each month',
      'everyNDays' => '$amt every ${r['n']} days',
      _ => amt,
    };
  }

  Future<void> _addRule() async {
    final rule = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RuleEditor(currency: _currency),
    );
    if (rule != null) setState(() => _rules.add(rule));
  }

  Widget _reminderRow() => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          IconBadge(
            icon: Icons.alarm_rounded,
            color: _remind ? AppColors.primary : AppColors.warning,
            size: 36,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _remind
                      ? 'Remind me at ${_time.format(context)}'
                      : 'No reminders',
                ),
                if (_remind)
                  InkWell(
                    onTap: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: _time,
                      );
                      if (t != null) setState(() => _time = t);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        'Change time',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Switch(value: _remind, onChanged: (v) => setState(() => _remind = v)),
        ],
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: t.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: t.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _StrategyTile extends StatelessWidget {
  const _StrategyTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme.primary;
    return Material(
      color: selected
          ? c.withValues(alpha: 0.16)
          : t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: selected ? c : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? c : t.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.textTheme.labelLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, size: 18, color: c),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.plan,
    required this.error,
    required this.currency,
  });
  final StrategyPlan? plan;
  final String? error;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (plan == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, color: t.colorScheme.error),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  error ?? '',
                  style: TextStyle(color: t.colorScheme.error),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final p = plan!;
    final preview = p.items
        .take(8)
        .map((i) => i.amount.format(compact: true))
        .join('  •  ');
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
            'Preview',
            style: t.textTheme.labelLarge?.copyWith(color: AppColors.accent),
          ),
          const SizedBox(height: 6),
          Text(
            '${p.count} ${p.isBoard ? 'boxes' : 'contributions'} • Total ${p.total.format()}',
            style: t.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (!p.isBoard) ...[
            const SizedBox(height: 4),
            Text(
              '${formatDate(p.items.first.dueDate!)}  →  ${formatDate(p.items.last.dueDate!)}',
              style: t.textTheme.bodySmall?.copyWith(color: Colors.white70),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            '$preview${p.count > 8 ? '  …' : ''}',
            style: t.textTheme.bodySmall?.copyWith(color: Colors.white),
          ),
          for (final w in p.warnings) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.auto_fix_high_rounded,
                  size: 16,
                  color: Colors.white70,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    w,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RuleEditor extends StatefulWidget {
  const _RuleEditor({required this.currency});
  final Currency currency;
  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> {
  String _kind = 'weekdays';
  final _amount = TextEditingController();
  final _days = TextEditingController(text: '1, 15');
  final _n = TextEditingController(text: '3');
  final Set<int> _wd = {1, 2, 3, 4, 5};
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _days.dispose();
    _n.dispose();
    super.dispose();
  }

  void _add() {
    final amt = parseMoney(_amount.text, widget.currency);
    if (amt == null || amt.minor <= 0) {
      return setState(() => _error = 'Enter a valid amount');
    }
    final rule = <String, dynamic>{'kind': _kind, 'amountMinor': amt.minor};
    switch (_kind) {
      case 'weekdays':
        if (_wd.isEmpty) {
          return setState(() => _error = 'Pick at least one weekday');
        }
        rule['weekdays'] = _wd.toList()..sort();
      case 'monthDays':
        final days =
            _days.text
                .split(RegExp(r'[,\s]+'))
                .map(int.tryParse)
                .whereType<int>()
                .where((d) => d >= 1 && d <= 31)
                .toSet()
                .toList()
              ..sort();
        if (days.isEmpty) {
          return setState(() => _error = 'Enter days like 1, 15');
        }
        rule['days'] = days;
      default:
        final n = int.tryParse(_n.text);
        if (n == null || n < 1) {
          return setState(() => _error = 'Enter a valid interval');
        }
        rule['n'] = n;
    }
    Navigator.pop(context, rule);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add rule', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'weekdays', label: Text('Weekdays')),
                ButtonSegment(value: 'monthDays', label: Text('Month days')),
                ButtonSegment(value: 'everyNDays', label: Text('Every N')),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() => _kind = s.first),
            ),
            const SizedBox(height: 12),
            if (_kind == 'weekdays')
              Wrap(
                spacing: 6,
                children: [
                  for (var i = 1; i <= 7; i++)
                    FilterChip(
                      label: Text(weekdayNames[i - 1]),
                      selected: _wd.contains(i),
                      onSelected: (v) =>
                          setState(() => v ? _wd.add(i) : _wd.remove(i)),
                    ),
                ],
              ),
            if (_kind == 'monthDays')
              TextField(
                controller: _days,
                decoration: const InputDecoration(
                  labelText: 'Days of month',
                  helperText: 'Separate with commas',
                ),
              ),
            if (_kind == 'everyNDays')
              TextField(
                controller: _n,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Every how many days',
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '${widget.currency.symbol} ',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _add, child: const Text('Add rule')),
          ],
        ),
      ),
    );
  }
}
