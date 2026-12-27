import 'package:equatable/equatable.dart';

import '../../core/money/currency.dart';
import '../../core/money/money.dart';
import '../entities/enums.dart';

/// Thrown when strategy parameters are missing or invalid. The message is safe
/// to show to the user.
class StrategyConfigException implements Exception {
  const StrategyConfigException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One planned contribution. Board boxes have no [dueDate]; scheduled
/// strategies always do.
class PlanItem extends Equatable {
  const PlanItem({required this.sequence, required this.amount, this.dueDate});
  final int sequence;
  final Money amount;
  final DateTime? dueDate;

  @override
  List<Object?> get props => [sequence, amount, dueDate];
}

class StrategyPlan extends Equatable {
  StrategyPlan({
    required this.type,
    required this.currency,
    required List<PlanItem> items,
    List<String> warnings = const [],
  }) : items = List.unmodifiable(items),
       warnings = List.unmodifiable(warnings);

  final StrategyType type;
  final Currency currency;
  final List<PlanItem> items;
  final List<String> warnings;

  int get count => items.length;
  bool get isBoard => items.isNotEmpty && items.every((i) => i.dueDate == null);
  Money get total => items.fold(Money.zero(currency), (s, i) => s + i.amount);

  /// Planned amount due on or before [date] (scheduled plans only).
  Money plannedUntil(DateTime date) => items
      .where((i) => i.dueDate != null && !i.dueDate!.isAfter(date))
      .fold(Money.zero(currency), (s, i) => s + i.amount);

  @override
  List<Object?> get props => [type, currency.code, items, warnings];
}

class StrategyRequest {
  const StrategyRequest({
    required this.currency,
    this.params = const {},
    this.startDate,
    this.endDate,
    this.target,
  });

  final Currency currency;

  /// Strategy specific parameters (stored in `Challenges.config`). Money values
  /// use the `...Minor` suffix and are integer minor units.
  final Map<String, dynamic> params;
  final DateTime? startDate;
  final DateTime? endDate;
  final Money? target;
}

/// A savings strategy turns a [StrategyRequest] into a deterministic plan.
/// Implementations must be pure: no I/O, no clock, no randomness without a seed.
abstract interface class SavingsStrategy {
  StrategyType get type;
  String get displayName;
  String get description;
  StrategyPlan generate(StrategyRequest request);
}

/// Typed access to the params map with friendly validation errors.
class Params {
  Params(this._m);
  final Map<String, dynamic> _m;

  int? optInt(String key) {
    final v = _m[key];
    if (v == null) return null;
    if (v is int) return v;
    if (v is num && v == v.roundToDouble()) return v.toInt();
    throw StrategyConfigException('"$key" must be a whole number.');
  }

  int reqInt(String key, {int? min, int? max, String? label}) {
    final v = optInt(key);
    final name = label ?? key;
    if (v == null) throw StrategyConfigException('$name is required.');
    if (min != null && v < min) {
      throw StrategyConfigException('$name must be at least $min.');
    }
    if (max != null && v > max) {
      throw StrategyConfigException('$name must be at most $max.');
    }
    return v;
  }

  String? optString(String key) => _m[key] as String?;
  bool boolOr(String key, bool fallback) => (_m[key] as bool?) ?? fallback;

  List<int> intList(String key, {required String label}) {
    final v = _m[key];
    if (v is! List || v.isEmpty) {
      throw StrategyConfigException('Choose at least one value for $label.');
    }
    return [for (final e in v) (e as num).toInt()];
  }

  List<Map<String, dynamic>> mapList(String key, {required String label}) {
    final v = _m[key];
    if (v is! List || v.isEmpty) {
      throw StrategyConfigException('Add at least one rule for $label.');
    }
    return [for (final e in v) Map<String, dynamic>.from(e as Map)];
  }
}

/// Safety cap so a typo (e.g. 10 years of daily boxes) cannot freeze the UI.
const int kMaxPlanItems = 5000;

void requireDates(StrategyRequest r) {
  if (r.startDate == null || r.endDate == null) {
    throw const StrategyConfigException('Start and end dates are required.');
  }
  if (r.endDate!.isBefore(r.startDate!)) {
    throw const StrategyConfigException(
      'End date must be on or after the start date.',
    );
  }
}
