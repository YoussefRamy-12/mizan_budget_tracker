abstract final class MoneyUnits {
  static const int piastresPerPound = 100;
  static const int maximumSafeMinorUnits = 9007199254740991;
  static int fromEgp(num value) => fromDecimalString(value.toString());
  static int parseEgp(String value) => fromDecimalString(value.replaceAll(',', '').trim());
  static int fromDecimalString(String input) {
    final m = RegExp(r'^([+-]?)(\d+)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$').firstMatch(input);
    if (m == null) throw FormatException('Invalid monetary value: $input');
    final negative = m.group(1) == '-';
    final fraction = m.group(3) ?? '';
    final exponent = int.tryParse(m.group(4) ?? '0') ?? 0;
    final digits = BigInt.parse(m.group(2)! + fraction);
    final shift = 2 - (fraction.length - exponent);
    if (shift > 16 && digits != BigInt.zero) throw RangeError('Monetary value outside supported range');
    if (shift < 0 && -shift > digits.toString().length) return 0;
    BigInt result;
    if (shift >= 0) {
      result = digits * BigInt.from(10).pow(shift);
    } else {
      final divisor = BigInt.from(10).pow(-shift);
      final quotient = digits ~/ divisor;
      final remainder = digits.remainder(divisor);
      result = quotient + (remainder * BigInt.two >= divisor ? BigInt.one : BigInt.zero);
    }
    if (negative) result = -result;
    if (result < BigInt.from(-maximumSafeMinorUnits) || result > BigInt.from(maximumSafeMinorUnits)) {
      throw RangeError('Monetary value outside supported range');
    }
    return result.toInt();
  }
  static int fromLegacyJsonNumber(num value) => fromEgp(value);
}
