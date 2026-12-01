abstract final class MoneyUnits {
  static const int piastresPerPound = 100;
  static const int maximumSafeMinorUnits = 9007199254740991;
  static int fromEgp(num value) => fromDecimalString(value.toString());
  /// Parses common monetary input forms:
  /// - 12,50 and 1.234,50 use a decimal comma.
  /// - 1,234.50 uses a grouping comma and decimal point.
  /// - 1,250 uses a grouping comma when the final group has three digits.
  static int parseEgp(String value) {
    final input = value.trim();
    if (input.isEmpty) throw const FormatException('Amount is empty');

    final commaCount = ','.allMatches(input).length;
    final dotCount = '.'.allMatches(input).length;
    var normalized = input;

    if (commaCount > 0 && dotCount > 0) {
      if (input.lastIndexOf(',') > input.lastIndexOf('.')) {
        normalized = input.replaceAll('.', '').replaceAll(',', '.');
      } else {
        normalized = input.replaceAll(',', '');
      }
    } else if (commaCount == 1) {
      final comma = input.lastIndexOf(',');
      final fractionalDigits = input.length - comma - 1;
      if (fractionalDigits == 1 || fractionalDigits == 2) {
        normalized = input.replaceFirst(',', '.');
      } else if (fractionalDigits == 3 &&
          RegExp(r'^[+-]?\\d{1,3},\\d{3}

    return fromDecimalString(normalized);
  }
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
).hasMatch(input)) {
        normalized = input.replaceAll(',', '');
      } else {
        throw FormatException('Invalid monetary grouping: $input');
      }
    } else if (commaCount > 1) {
      final lastComma = input.lastIndexOf(',');
      final trailingDigits = input.length - lastComma - 1;
      if (trailingDigits == 1 || trailingDigits == 2) {
        final integerPart = input.substring(0, lastComma);
        if (!RegExp(r'^[+-]?\\d{1,3}(?:,\\d{3})+

    return fromDecimalString(normalized);
  }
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
).hasMatch(integerPart)) {
          throw FormatException('Invalid monetary grouping: $input');
        }
        normalized = integerPart.replaceAll(',', '') +
            '.' +
            input.substring(lastComma + 1);
      } else if (RegExp(r'^[+-]?\\d{1,3}(?:,\\d{3})+

    return fromDecimalString(normalized);
  }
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
).hasMatch(input)) {
        normalized = input.replaceAll(',', '');
      } else {
        throw FormatException('Invalid monetary grouping: $input');
      }
    }

    return fromDecimalString(normalized);
  }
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
