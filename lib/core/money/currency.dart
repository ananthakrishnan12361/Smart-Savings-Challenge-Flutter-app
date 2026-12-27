/// Supported currencies. Amounts are always stored as integer minor units
/// (paise, cents, ...) and never as floating point numbers.
class Currency {
  const Currency({
    required this.code,
    required this.symbol,
    required this.name,
    required this.locale,
    this.decimalDigits = 2,
  });

  final String code;
  final String symbol;
  final String name;

  /// Locale used only for digit grouping (INR => 1,00,000).
  final String locale;
  final int decimalDigits;

  int get minorPerMajor {
    var v = 1;
    for (var i = 0; i < decimalDigits; i++) {
      v *= 10;
    }
    return v;
  }

  static const inr = Currency(
    code: 'INR',
    symbol: '₹',
    name: 'Indian Rupee',
    locale: 'en_IN',
  );
  static const usd = Currency(
    code: 'USD',
    symbol: '\$',
    name: 'US Dollar',
    locale: 'en_US',
  );
  static const eur = Currency(
    code: 'EUR',
    symbol: '€',
    name: 'Euro',
    locale: 'de_DE',
  );
  static const gbp = Currency(
    code: 'GBP',
    symbol: '£',
    name: 'British Pound',
    locale: 'en_GB',
  );
  static const aed = Currency(
    code: 'AED',
    symbol: 'AED ',
    name: 'UAE Dirham',
    locale: 'en_US',
  );
  static const jpy = Currency(
    code: 'JPY',
    symbol: '¥',
    name: 'Japanese Yen',
    locale: 'ja_JP',
    decimalDigits: 0,
  );

  static const supported = <Currency>[inr, usd, eur, gbp, aed, jpy];

  static Currency fromCode(String code) =>
      supported.firstWhere((c) => c.code == code, orElse: () => inr);
}
