/// Strict amount parser for the Quick Add expense flow.
///
/// Values are capped at EGP 1,000,000 (100,000,000 piastres). The cap keeps
/// accidental extra zeroes out while remaining far above normal personal
/// expense amounts. Parsing is performed with integer arithmetic only.
abstract final class QuickAddAmountParser {
  static const int maximumMinorUnits = 100000000;

  static int parse(String input) {
    final normalized = _normalizeDigits(input.trim())
        .replaceAll('\u066B', '.')
        .replaceAll(',', '.');

    if (normalized.isEmpty) {
      throw const FormatException('Amount is required');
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
