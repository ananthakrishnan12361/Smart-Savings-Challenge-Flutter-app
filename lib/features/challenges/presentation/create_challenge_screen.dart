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
import '../../../core/widgets/responsive_body.dart';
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

    return Scaffold(
      appBar: AppBar(title: const Text('New challenge')),
      body: SafeArea(
        child: ResponsiveBody(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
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
                const SizedBox(height: 12),
                TextFormField(
                  controller: _desc,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<Currency>(
                        isExpanded: true,
                        initialValue: _currency,
                        decoration: const InputDecoration(
                          labelText: 'Currency',
                        ),
                        items: [
                          for (final c in Currency.supported)
                            DropdownMenuItem(
                              value: c,
                              child: Text('${c.code} ${c.symbol.trim()}'),
                            ),
                        ],
                        onChanged: (v) => setState(() => _currency = v!),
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
                        selected: {_category},
                        onSelectionChanged: (s) =>
                            setState(() => _category = s.first),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Strategy',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in ref.watch(strategyRegistryProvider).all)
                      ChoiceChip(
                        label: Text(s.displayName),
                        selected: _type == s.type,
                        onSelected: (_) => setState(() => _type = s.type),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  strategy.description,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                ..._strategyFields(),
                const SizedBox(height: 12),
                _reminderRow(),
                const SizedBox(height: 16),
                _PreviewCard(plan: plan, error: error, currency: _currency),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: (_busy || plan == null) ? null : _save,
                  icon: const Icon(Icons.flag_rounded),
                  label: const Text('Create challenge'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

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

  Widget _dateButton(
    String label,
    DateTime? value,
    ValueChanged<DateTime?> onPick,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          alignment: Alignment.centerLeft,
        ),
        icon: const Icon(Icons.calendar_today_rounded, size: 18),
        label: Text('$label: ${value == null ? 'none' : formatDate(value)}'),
        onPressed: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value ?? _start,
            firstDate: DateTime(2020),
            lastDate: DateTime(2100),
          );
          if (d != null) onPick(dateOnly(d));
        },
      ),
    );
  }

  List<Widget> _strategyFields() {
    final startEnd = [
      _dateButton('Start date', _start, (d) => setState(() => _start = d!)),
      _dateButton('End date', _end, (d) => setState(() => _end = d)),
    ];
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
          const SizedBox(height: 12),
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
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Shuffle boxes'),
            subtitle: const Text('Random order makes it a surprise game'),
            value: _shuffle,
            onChanged: (v) => setState(() => _shuffle = v),
          ),
          _dateButton('Start date', _start, (d) => setState(() => _start = d!)),
          _dateButton(
            'End date (optional)',
            _end,
            (d) => setState(() => _end = d),
          ),
        ];
      case StrategyType.fixedDaily:
        return [_money('amount', 'Daily amount'), ...startEnd];
      case StrategyType.progressiveDaily:
        return [
          _money('startAmt', 'Day 1 amount'),
          _money('step', 'Increase per day', required: false),
          _number('days', 'Number of days'),
          _dateButton('Start date', _start, (d) => setState(() => _start = d!)),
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
          _dateButton('Start date', _start, (d) => setState(() => _start = d!)),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          const Icon(Icons.alarm_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _remind
                  ? 'Remind me at ${_time.format(context)}'
                  : 'No reminders',
            ),
          ),
          if (_remind)
            TextButton(
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _time,
                );
                if (t != null) setState(() => _time = t);
              },
              child: const Text('Change'),
            ),
          Switch(value: _remind, onChanged: (v) => setState(() => _remind = v)),
        ],
      ),
    ),
  );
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Preview',
              style: t.textTheme.labelLarge?.copyWith(
                color: t.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${p.count} ${p.isBoard ? 'boxes' : 'contributions'} • Total ${p.total.format()}',
              style: t.textTheme.titleMedium,
            ),
            if (!p.isBoard) ...[
              const SizedBox(height: 4),
              Text(
                '${formatDate(p.items.first.dueDate!)}  →  ${formatDate(p.items.last.dueDate!)}',
                style: t.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            Text(
              '$preview${p.count > 8 ? '  …' : ''}',
              style: t.textTheme.bodySmall,
            ),
            for (final w in p.warnings) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.auto_fix_high_rounded, size: 16),
                  const SizedBox(width: 6),
                  Expanded(child: Text(w, style: t.textTheme.bodySmall)),
                ],
              ),
            ],
          ],
        ),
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
