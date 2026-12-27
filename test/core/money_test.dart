import 'package:flutter_test/flutter_test.dart';
import 'package:smart_savings_challenge/core/money/currency.dart';
import 'package:smart_savings_challenge/core/money/money.dart';

void main() {
  test('INR uses Indian digit grouping', () {
    expect(Money.major(100000).format(), '₹1,00,000');
    expect(Money.major(32500).format(), '₹32,500');
  });

  test('keeps paise exactly', () {
    expect(const Money(12550).format(), '₹125.50');
    expect((const Money(10) + const Money(20)).minor, 30);
  });

  test('percentOf handles zero total', () {
    expect(Money.major(5).percentOf(const Money.zero()), 0);
    expect(Money.major(32500).percentOf(Money.major(100000)), 32.5);
  });

  test('mixing currencies throws', () {
    expect(
      () => Money.major(1) + Money.major(1, Currency.usd),
      throwsArgumentError,
    );
  });

  test('JPY has no decimals', () {
    expect(Money.major(1500, Currency.jpy).minor, 1500);
  });
}
