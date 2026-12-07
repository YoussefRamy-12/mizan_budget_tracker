/// Strict amount parser for the Quick Add expense flow.
///
/// Values are capped at EGP 1,000,000 (100,000,000 piastres). Parsing uses
/// integer arithmetic only, including grouped and decimal input.
abstract final class QuickAddAmountParser {
  static const int maximumMinorUnits = 100000000;

  static int parse(String input) {
    final normalized = _normalizeAmount(_normalizeDigits(input.trim()));
    if (normalized == null || normalized.isEmpty) {
      throw const FormatException('Enter a valid amount with up to 2 decimals');
    }

    final match =
        RegExp(r'^([0-9]+)(?:\.([0-9]{1,2}))?$').firstMatch(normalized);
    if (match == null) {
      throw const FormatException('Enter a valid amount with up to 2 decimals');
    }

    final whole = BigInt.parse(match.group(1)!);
    final fraction = (match.group(2) ?? '').padRight(2, '0');
    final piastres = BigInt.parse(fraction.isEmpty ? '0' : fraction);
    final total = whole * BigInt.from(100) + piastres;

    if (total <= BigInt.zero) {
      throw const FormatException('Amount must be greater than zero');
    }
    if (total > BigInt.from(maximumMinorUnits)) {
      throw const FormatException('Amount exceeds EGP 1,000,000');
    }
    return total.toInt();
  }

  static int? tryParse(String input) {
    try {
      return parse(input);
    } on FormatException {
      return null;
    }
  }

  /// Converts accepted grouping separators to digits and the decimal
  /// separator to a dot. A lone comma with exactly three trailing digits is
  /// grouping; a lone dot remains decimal. With both comma and dot, the last
  /// separator is decimal and the other must form valid three-digit groups.
  /// Arabic ٬ is grouping and Arabic ٫ is decimal.
  static String? _normalizeAmount(String value) {
    final normalized = value.replaceAll('\u066C', ',').replaceAll('\u066B', '.');
    if (!RegExp(r'^[0-9.,]+$').hasMatch(normalized)) return null;

    final comma = normalized.lastIndexOf(',');
    final dot = normalized.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      final decimalSeparator = comma > dot ? ',' : '.';
      final groupingSeparator = decimalSeparator == ',' ? '.' : ',';
      final decimalIndex = normalized.lastIndexOf(decimalSeparator);
      final fraction = normalized.substring(decimalIndex + 1);
      if (fraction.isEmpty || fraction.length > 2) return null;
      final whole = normalized.substring(0, decimalIndex);
      if (!_isValidGroupedInteger(whole, groupingSeparator)) return null;
      return '${whole.replaceAll(groupingSeparator, '')}.$fraction';
    }

    if (comma >= 0) {
      if (_isValidGroupedInteger(normalized, ',')) {
        return normalized.replaceAll(',', '');
      }
      final parts = normalized.split(',');
      if (parts.length != 2 ||
          parts[1].isEmpty ||
          parts[1].length > 2 ||
          !RegExp(r'^\d+$').hasMatch(parts[0])) {
        return null;
      }
      return '${parts[0]}.${parts[1]}';
    }

    if (dot >= 0) {
      final parts = normalized.split('.');
      if (parts.length != 2 ||
          parts[1].isEmpty ||
          parts[1].length > 2 ||
          !RegExp(r'^\d+$').hasMatch(parts[0])) {
        return null;
      }
      return normalized;
    }

    return RegExp(r'^\d+$').hasMatch(normalized) ? normalized : null;
  }

  static bool _isValidGroupedInteger(String value, String separator) {
    final escaped = RegExp.escape(separator);
    return RegExp('^\\d{1,3}(?:$escaped\\d{3})+$').hasMatch(value) ||
        (separator == ',' && RegExp(r'^\d+$').hasMatch(value));
  }

  static String _normalizeDigits(String value) {
    final result = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        result.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        result.writeCharCode(0x30 + rune - 0x06F0);
      } else {
        result.writeCharCode(rune);
      }
    }
    return result.toString();
  }
}
).hasMatch(parts[0])) {
        return null;
      }
      return '${parts[0]}.${parts[1]}';
    }

    if (dot >= 0) {
      final parts = normalized.split('.');
      if (parts.length != 2 ||
          parts[1].isEmpty ||
          parts[1].length > 2 ||
          !RegExp(r'^\d+$').hasMatch(parts[0])) {
        return null;
      }
      return normalized;
    }

    return RegExp(r'^\d+$').hasMatch(normalized) ? normalized : null;
  }

  static bool _isValidGroupedInteger(String value, String separator) {
    final escaped = RegExp.escape(separator);
    return RegExp('^\\d{1,3}(?:$escaped\\d{3})+$').hasMatch(value) ||
        (separator == ',' && RegExp(r'^\d+$').hasMatch(value));
  }

  static String _normalizeDigits(String value) {
    final result = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        result.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        result.writeCharCode(0x30 + rune - 0x06F0);
      } else {
        result.writeCharCode(rune);
      }
    }
    return result.toString();
  }
}
