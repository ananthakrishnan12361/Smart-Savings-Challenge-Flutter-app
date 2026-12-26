import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

import 'currency.dart';

/// Immutable money value stored in integer minor units.
class Money extends Equatable implements Comparable<Money> {
  const Money(this.minor, [this.currency = Currency.inr]);

  /// Creates money from a major amount, e.g. `Money.major(100)` = ₹100.
  factory Money.major(int major, [Currency currency = Currency.inr]) =>
      Money(major * currency.minorPerMajor, currency);

  const Money.zero([this.currency = Currency.inr]) : minor = 0;

  final int minor;
  final Currency currency;

  Money operator +(Money o) => _same(o, minor + o.minor);
  Money operator -(Money o) => _same(o, minor - o.minor);
  Money operator *(int f) => Money(minor * f, currency);
  bool operator >(Money o) => minor > o.minor;
  bool operator <(Money o) => minor < o.minor;
  bool operator >=(Money o) => minor >= o.minor;
  bool operator <=(Money o) => minor <= o.minor;

  Money _same(Money o, int v) {
    if (o.currency.code != currency.code) {
      throw ArgumentError('Currency mismatch: ${currency.code} vs ${o.currency.code}');
    }
    return Money(v, currency);
  }

  /// Percentage (0..100+) of [total] that this represents. 0 if total is 0.
  double percentOf(Money total) => total.minor == 0 ? 0 : minor * 100 / total.minor;

  /// "₹1,00,000" — decimals only if present. [compact] gives "₹1L".
  String format({bool compact = false, bool forceDecimals = false}) {
    if (compact) {
      return NumberFormat.compactCurrency(
        locale: currency.locale,
        symbol: currency.symbol,
        decimalDigits: 1,
      ).format(minor / currency.minorPerMajor);
    }
    final hasFraction = minor % currency.minorPerMajor != 0;
    final f = NumberFormat.currency(
      locale: currency.locale,
      symbol: currency.symbol,
      decimalDigits: (hasFraction || forceDecimals) ? currency.decimalDigits : 0,
    );
    return f.format(minor / currency.minorPerMajor);
  }

  @override
  int compareTo(Money other) => minor.compareTo(other.minor);

  @override
  String toString() => format();

  @override
  List<Object?> get props => [minor, currency.code];
}
