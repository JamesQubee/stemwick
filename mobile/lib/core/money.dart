import 'package:intl/intl.dart';

/// Whole minor units: cents, kopecks. The dong has no minor unit, so there 1 means 1 dong.
class Money {
  const Money(this.amount, this.currency);

  final int amount;
  final String currency;

  static int decimalsOf(String currency) => currency == 'VND' ? 0 : 2;

  static const _signs = {'EUR': '€', 'USD': r'$', 'RUB': '₽', 'VND': 'đ'};

  /// "47,30 €" in Russian, "€47.30" in English. Round amounts in roubles lose their ",00".
  String format(String locale) {
    final decimals = decimalsOf(currency);
    final whole = currency == 'RUB' && amount % 100 == 0;
    final digits = NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: whole ? 0 : decimals);
    final number = digits.format(amount.abs() / (decimals == 0 ? 1 : 100));
    final sign = _signs[currency] ?? currency;
    final minus = amount < 0 ? '−' : '';
    final before = locale.startsWith('en') && (currency == 'EUR' || currency == 'USD');
    return before ? '$minus$sign$number' : '$minus$number $sign';
  }

  Money operator *(int n) => Money(amount * n, currency);
  Money operator +(Money other) {
    assert(other.currency == currency);
    return Money(amount + other.amount, currency);
  }

  @override
  bool operator ==(Object other) => other is Money && other.amount == amount && other.currency == currency;
  @override
  int get hashCode => Object.hash(amount, currency);
  @override
  String toString() => '$amount $currency';
}
