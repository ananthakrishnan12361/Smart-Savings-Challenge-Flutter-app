import '../../core/money/money.dart';
import '../../core/utils/calendar.dart';
import '../entities/enums.dart';
import 'strategy.dart';

StrategyPlan _plan(
  StrategyType type,
  StrategyRequest r,
  List<(DateTime, int)> dated, [
  List<String> warnings = const [],
]) {
  if (dated.isEmpty) {
    throw const StrategyConfigException(
      'No contributions fall inside this date range.',
    );
  }
  if (dated.length > kMaxPlanItems) {
    throw const StrategyConfigException(
      'Date range is too long for this schedule. Shorten it.',
    );
  }
  return StrategyPlan(
    type: type,
    currency: r.currency,
    items: [
      for (var i = 0; i < dated.length; i++)
        PlanItem(
          sequence: i + 1,
          amount: Money(dated[i].$2, r.currency),
          dueDate: dated[i].$1,
        ),
    ],
    warnings: warnings,
  );
}

/// Same amount every day. Params: `amountMinor`.
class FixedDailyStrategy implements SavingsStrategy {
  const FixedDailyStrategy();
  @override
  StrategyType get type => StrategyType.fixedDaily;
  @override
  String get displayName => 'Fixed daily savings';
  @override
  String get description => 'Save the same amount every day.';

  @override
  StrategyPlan generate(StrategyRequest r) {
    requireDates(r);
    final amount = Params(r.params)
        .reqInt('amountMinor', min: 1, label: 'Daily amount');
    return _plan(type, r, [
      for (final d in eachDay(r.startDate!, r.endDate!)) (d, amount),
    ]);
  }
}

/// Day n saves start + (n-1) * increment. Params: `startAmountMinor`,
/// `incrementMinor`, `durationDays` (or an end date), `adjustLastToTarget`.
class ProgressiveDailyStrategy implements SavingsStrategy {
  const ProgressiveDailyStrategy();
  @override
  StrategyType get type => StrategyType.progressiveDaily;
  @override
  String get displayName => 'Progressive daily savings';
  @override
  String get description => 'Day 1 ₹1, day 2 ₹2, day 3 ₹3 and so on.';

  @override
  StrategyPlan generate(StrategyRequest r) {
    final p = Params(r.params);
    final start = r.startDate;
    if (start == null) {
      throw const StrategyConfigException('Start date is required.');
    }
    final first = p.reqInt(
      'startAmountMinor',
      min: 1,
      label: 'Starting amount',
    );
    final inc = p.reqInt('incrementMinor', min: 0, label: 'Increment');
    final days =
        p.optInt('durationDays') ??
        (r.endDate == null ? null : daysBetween(start, r.endDate!) + 1);
    if (days == null || days < 1) {
      throw const StrategyConfigException('Duration is required.');
    }
    if (days > kMaxPlanItems) {
      throw const StrategyConfigException('Duration is too long.');
    }

    final amounts = [for (var i = 0; i < days; i++) first + i * inc];
    final warnings = <String>[];
    final target = r.target;
    if (target != null && target.minor > 0) {
      final sum = amounts.fold<int>(0, (a, b) => a + b);
      if (sum != target.minor) {
        if (p.boolOr('adjustLastToTarget', false) &&
            target.minor - (sum - amounts.last) > 0) {
          amounts[amounts.length - 1] = target.minor - (sum - amounts.last);
          warnings.add('Final day adjusted to match the target.');
        } else {
          final diff = target.minor - sum;
          warnings.add(
            diff > 0
                ? 'Plan is short of the target by ${Money(diff, r.currency)}.'
                : 'Plan exceeds the target by ${Money(-diff, r.currency)}.',
          );
        }
      }
    }
    return _plan(type, r, [
      for (var i = 0; i < days; i++) (addDays(start, i), amounts[i]),
    ], warnings);
  }
}

/// Chosen weekdays (1 = Monday ... 7 = Sunday). Params: `weekdays`, `amountMinor`.
class WeeklyStrategy implements SavingsStrategy {
  const WeeklyStrategy();
  @override
  StrategyType get type => StrategyType.weekly;
  @override
  String get displayName => 'Weekly savings';
  @override
  String get description => 'Save on the weekdays you choose.';

  @override
  StrategyPlan generate(StrategyRequest r) {
    requireDates(r);
    final p = Params(r.params);
    final days = p.intList('weekdays', label: 'weekdays').toSet();
    if (days.any((d) => d < 1 || d > 7)) {
      throw const StrategyConfigException(
        'Weekdays must be 1 (Mon) to 7 (Sun).',
      );
    }
    final amount = p.reqInt('amountMinor', min: 1, label: 'Amount');
    return _plan(type, r, [
      for (final d in eachDay(r.startDate!, r.endDate!))
        if (days.contains(d.weekday)) (d, amount),
    ]);
  }
}

/// One contribution a month on [dayOfMonth]; short months use their last day
/// (31st => 28/29 Feb, 30 Apr). Params: `dayOfMonth`, `amountMinor`.
class MonthlyStrategy implements SavingsStrategy {
  const MonthlyStrategy();
  @override
  StrategyType get type => StrategyType.monthly;
  @override
  String get displayName => 'Monthly savings';
  @override
  String get description => 'Save a fixed amount on a chosen day each month.';

  @override
  StrategyPlan generate(StrategyRequest r) {
    requireDates(r);
    final p = Params(r.params);
    final dom = p.reqInt('dayOfMonth', min: 1, max: 31, label: 'Day of month');
    final amount = p.reqInt('amountMinor', min: 1, label: 'Amount');
    final out = <(DateTime, int)>[];
    var y = r.startDate!.year, m = r.startDate!.month;
    while (true) {
      final due = DateTime(
        y,
        m,
        dom < daysInMonth(y, m) ? dom : daysInMonth(y, m),
      );
      if (due.isAfter(r.endDate!)) break;
      if (!due.isBefore(r.startDate!)) out.add((due, amount));
      m++;
      if (m > 12) {
        m = 1;
        y++;
      }
      if (out.length > kMaxPlanItems) break;
    }
    return _plan(type, r, out);
  }
}

/// Week n saves n * base. Params: `baseMinor`, `weeks` (default 52), `reverse`.
class FiftyTwoWeekStrategy implements SavingsStrategy {
  const FiftyTwoWeekStrategy();
  @override
  StrategyType get type => StrategyType.fiftyTwoWeek;
  @override
  String get displayName => '52-week challenge';
  @override
  String get description => 'Save a little more every week for a year.';

  @override
  StrategyPlan generate(StrategyRequest r) {
    final p = Params(r.params);
    final start = r.startDate;
    if (start == null) {
      throw const StrategyConfigException('Start date is required.');
    }
    final base = p.reqInt('baseMinor', min: 1, label: 'Base amount');
    final weeks = p.optInt('weeks') ?? 52;
    if (weeks < 1 || weeks > 520) {
      throw const StrategyConfigException('Weeks must be between 1 and 520.');
    }
    final reverse = p.boolOr('reverse', false);
    return _plan(type, r, [
      for (var w = 1; w <= weeks; w++)
        (addDays(start, 7 * (w - 1)), base * (reverse ? weeks - w + 1 : w)),
    ]);
  }
}

/// User-defined rules. Params: `rules`: list of
///  * {kind: weekdays, weekdays: [1..7], amountMinor}
///  * {kind: monthDays, days: [1, 15], amountMinor}   (twice a month etc.)
///  * {kind: everyNDays, n, amountMinor}
///  * {kind: oneOff, date: "yyyy-MM-dd", amountMinor}
/// Several rules on one day produce several items.
class CustomStrategy implements SavingsStrategy {
  const CustomStrategy();
  @override
  StrategyType get type => StrategyType.custom;
  @override
  String get displayName => 'Custom schedule';
  @override
  String get description =>
      'Combine your own rules, for example ₹100 on weekdays and ₹500 on Sundays.';

  @override
  StrategyPlan generate(StrategyRequest r) {
    requireDates(r);
    final rules = Params(r.params)
        .mapList('rules', label: 'the custom schedule');
    final out = <(DateTime, int)>[];
    for (final rule in rules) {
      final p = Params(rule);
      final amount = p.reqInt('amountMinor', min: 1, label: 'Amount');
      switch (rule['kind']) {
        case 'weekdays':
          final wd = p.intList('weekdays', label: 'weekdays').toSet();
          for (final d in eachDay(r.startDate!, r.endDate!)) {
            if (wd.contains(d.weekday)) out.add((d, amount));
          }
        case 'monthDays':
          final days = p.intList('days', label: 'days of the month').toSet();
          for (final d in eachDay(r.startDate!, r.endDate!)) {
            final dim = daysInMonth(d.year, d.month);
            // a "31st" rule falls on the last day of shorter months, once.
            if (days.any((x) => (x > dim ? dim : x) == d.day)) {
              out.add((d, amount));
            }
          }
        case 'everyNDays':
          final n = p.reqInt('n', min: 1, label: 'Interval');
          for (
            var d = dateOnly(r.startDate!);
            !d.isAfter(r.endDate!);
            d = addDays(d, n)
          ) {
            out.add((d, amount));
          }
        case 'oneOff':
          final s = p.optString('date');
          if (s == null) {
            throw const StrategyConfigException('One-off rule needs a date.');
          }
          final d = DateTime.parse(s);
          if (!d.isBefore(dateOnly(r.startDate!)) && !d.isAfter(r.endDate!)) {
            out.add((dateOnly(d), amount));
          }
        default:
          throw StrategyConfigException('Unknown rule "${rule['kind']}".');
      }
      if (out.length > kMaxPlanItems) break;
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return _plan(type, r, out);
  }
}
