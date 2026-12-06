import 'package:decimal/decimal.dart';

/// An exact amount. The API sends money as decimal strings ("300.30"); it is
/// parsed straight into a [Decimal] and never passes through `double`.
/// The only `double` this class hands out is [shareOf], for drawing bar
/// widths — presentation geometry, never a financial figure.
class Money implements Comparable<Money> {
  Money._(this.value);

  /// From the API's decimal string. Throws [FormatException] on anything else.
  factory Money.parse(String text) => Money._(Decimal.parse(text.trim()));

  static final zero = Money._(Decimal.zero);

  static final _hundred = Decimal.fromInt(100);

  /// From a whole number of piasters (1/100 of the unit) — exact.
  factory Money.fromPiasters(int piasters) => Money._((Decimal.fromInt(piasters) / _hundred).toDecimal());

  /// The amount in whole piasters (half away from zero). Used to animate a
  /// figure counting up through exact two-decimal steps.
  int get piasters => (value * _hundred).round().toBigInt().toInt();

  final Decimal value;

  bool get isZero => value == Decimal.zero;
  bool get isNegative => value < Decimal.zero;
  bool get isPositive => value > Decimal.zero;

  Money abs() => Money._(value.abs());
  Money operator -() => Money._(-value);
  Money operator +(Money other) => Money._(value + other.value);
  Money operator -(Money other) => Money._(value - other.value);
  bool operator >(Money other) => value > other.value;
  bool operator <(Money other) => value < other.value;

  @override
  int compareTo(Money other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) => other is Money && other.value == value;

  @override
  int get hashCode => value.hashCode;

  /// This amount as a fraction of [whole] (0 when [whole] is zero), for bar widths only.
  double shareOf(Money whole) => whole.isZero ? 0 : (value / whole.value).toDouble();

  /// "12,345.50": two decimals (half away from zero, like the web's Intl formatting),
  /// thousands grouped, Latin digits, no sign (callers add "−" / "+").
  String formatAbs() {
    final fixed = value.abs().round(scale: 2).toStringAsFixed(2);
    final dot = fixed.indexOf('.');
    final whole = fixed.substring(0, dot);
    final grouped = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
      grouped.write(whole[i]);
    }
    return '$grouped${fixed.substring(dot)}';
  }

  @override
  String toString() => value.toString();
}
