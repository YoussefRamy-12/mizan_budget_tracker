import 'package:flutter/foundation.dart';

enum ParsedDirection { expense, income, unknown }

enum ParseConfidence { low, medium, high }

@immutable
class ParsedMessage {
  ParsedMessage({
    required this.direction,
    required this.amountPiastres,
    required this.currency,
    required this.merchant,
    required this.date,
    required this.confidence,
    required List<String> reasons,
  }) : reasons = List.unmodifiable(reasons);

  final ParsedDirection direction;
  final int? amountPiastres;
  final String? currency;
  final String? merchant;
  final DateTime? date;
  final ParseConfidence confidence;
  final List<String> reasons;
}

/// Deterministic on-device parser. Numeric dates are day-first.
abstract final class BankMessageParser {
  static const maximumInputLength = 2000;
  static const maximumMerchantLength = 64;

  static ParsedMessage parse(String input,
      {required DateTime Function() clock}) {
    try {
      if (input.trim().isEmpty) return _empty('No message was provided.');
      if (input.length > maximumInputLength) {
        return _empty('Message is too long. Paste up to 2,000 characters.');
      }
      final today = _day(clock());
      final normalized = _normalizeDigits(input);
      // Remove 8+ digit card/account-like runs before any extraction.
      final safe = normalized.replaceAll(
        RegExp(r'(?<!\d)(?:\d[ -]?){7,}\d(?!\d)'),
        ' ',
      );
      final reasons = <String>[];
      if (safe != normalized) {
        reasons.add('A long card or account number was excluded for privacy.');
      }
      final lower = safe.toLowerCase();

      final security = RegExp(
        r'\botp\b|verification\s+code|verify\s+your|login\s+alert|new\s+login|sign[\s-]?in\s+alert|رمز\s*التحقق|كود\s*(?:التحقق|التفعيل)|محاولة\s*تسجيل\s*الدخول',
        caseSensitive: false,
      ).hasMatch(lower);
      final promotion = RegExp(
        r'(?:%|\bpromo(?:tion)?\b|\boffer\b|\bdiscount\b|\bcoupon\b|عرض|كوبون|خصم\s*\d+\s*%|\d+\s*%\s*خصم)',
        caseSensitive: false,
      ).hasMatch(lower);
      if (security || promotion) {
        return ParsedMessage(
          direction: ParsedDirection.unknown,
          amountPiastres: null,
          currency: _currency(safe),
          merchant: null,
          date: null,
          confidence: ParseConfidence.low,
          reasons: [
            ...reasons,
            security
                ? 'This looks like a verification or login message, not a transaction.'
                : 'This looks like a promotion or discount, not a transaction.',
          ],
        );
      }

      final debit = RegExp(
        r'\b(?:debited|debit|purchase|purchased|paid|payment|withdrawal|withdrawn|spent|charged)\b|تم\s*خصم|خصم\s*من\s*حسابك|شراء|سحب|دفع',
        caseSensitive: false,
      ).hasMatch(lower);
      final credit = RegExp(
        r'\b(?:credited|credit|received|deposited|deposit|incoming\s+transfer)\b|تم\s*إضافة|إيداع|استلام|تحويل\s*وارد',
        caseSensitive: false,
      ).hasMatch(lower);
      final direction = debit == credit
          ? ParsedDirection.unknown
          : debit
              ? ParsedDirection.expense
              : ParsedDirection.income;
      if (direction == ParsedDirection.unknown) {
        reasons.add(debit && credit
            ? 'Both debit and credit wording appears; choose the direction manually.'
            : 'The message does not clearly identify money going out or coming in.');
      }

      final currency = _currency(safe);
      final date = _extractDate(safe, today);
      if (date.warning != null) reasons.add(date.warning!);

      final candidates = _findAmounts(safe, date.start, date.end);
      final ranked = <_Candidate>[];
      for (final candidate in candidates) {
        final balanceBefore = RegExp(
          r'balance|available|رصيد|الرصيد\s*المتاح|المتاح',
          caseSensitive: false,
        ).allMatches(safe).any(
            (m) => m.end <= candidate.start && candidate.start - m.end <= 32);
        final balanceAfter = RegExp(
          r'balance|available|رصيد|الرصيد\s*المتاح|المتاح',
          caseSensitive: false,
        ).allMatches(safe).any(
            (m) => m.start >= candidate.end && m.start - candidate.end <= 12);
        final transactionBefore = RegExp(
          r'debited|debit|purchase|purchased|paid|payment|withdrawal|withdrawn|spent|charged|credited|credit|received|deposited|deposit|خصم|شراء|سحب|دفع|إضافة|إيداع|استلام|تحويل',
          caseSensitive: false,
        ).allMatches(safe.substring(0, candidate.start)).isNotEmpty;
        if (balanceBefore || (balanceAfter && !transactionBefore)) continue;

        final from = (candidate.start - 34).clamp(0, safe.length);
        final to = (candidate.end + 34).clamp(0, safe.length);
        final context = lower.substring(from, to);
        final hasTransactionKeyword = RegExp(
          r'debited|debit|purchase|purchased|paid|payment|withdrawal|withdrawn|spent|charged|credited|credit|received|deposited|deposit|خصم|شراء|سحب|دفع|إضافة|إيداع|استلام|تحويل',
          caseSensitive: false,
        ).hasMatch(context);
        final hasCurrencyMarker = RegExp(
          r'\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b|جنيه|ج\.م|جم',
          caseSensitive: false,
        ).hasMatch(context);
        ranked.add(candidate.withScore(
          (hasTransactionKeyword ? 2 : 0) + (hasCurrencyMarker ? 2 : 0),
        ));
      }

      int? amount;
      var ambiguous = false;
      if (ranked.isNotEmpty) {
        ranked.sort((a, b) => b.score.compareTo(a.score));
        final best = ranked.first;
        ambiguous = ranked.length > 1 &&
            ranked[1].score == best.score &&
            ranked[1].value != best.value;
        if (ambiguous) {
          reasons.add(
              'Several amounts look equally plausible; enter the transaction amount manually.');
        } else {
          amount = _toPiastres(best.value);
          if (amount == null) {
            reasons.add(
                'The amount is outside the supported EGP range; enter it manually.');
          }
        }
      } else {
        reasons.add('No unambiguous transaction amount was found.');
      }

      if (currency != 'EGP' && amount != null) {
        amount = null;
        reasons.add(
            'The message uses $currency. Enter the EGP amount yourself; no conversion was made.');
      }

      final merchant = _extractMerchant(safe);
      if (merchant == null) {
        reasons.add('Merchant could not be identified; you can enter a note.');
      }
      final complete = direction != ParsedDirection.unknown && amount != null;
      final confidence = direction == ParsedDirection.unknown || ambiguous
          ? ParseConfidence.low
          : complete
              ? (reasons.isEmpty
                  ? ParseConfidence.high
                  : ParseConfidence.medium)
              : ParseConfidence.medium;

      return ParsedMessage(
        direction: direction,
        amountPiastres: amount,
        currency: currency,
        merchant: merchant,
        date: date.date,
        confidence: confidence,
        reasons: reasons,
      );
    } catch (_) {
      return _empty(
          'The message could not be read safely. Enter the details manually.');
    }
  }

  static ParsedMessage _empty(String reason) => ParsedMessage(
        direction: ParsedDirection.unknown,
        amountPiastres: null,
        currency: null,
        merchant: null,
        date: null,
        confidence: ParseConfidence.low,
        reasons: [reason],
      );

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _normalizeDigits(String value) {
    final out = StringBuffer();
    for (final rune in value.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + rune - 0x06F0);
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  static String _currency(String text) {
    const rules = <String, String>{
      'CAD': r'\bCAD\b|C\$',
      'AUD': r'\bAUD\b|A\$',
      'SGD': r'\bSGD\b|S\$',
      'HKD': r'\bHKD\b|HK\$',
      'NZD': r'\bNZD\b|NZ\$',
      'USD': r'\bUSD\b|\$|US\s*DOLLARS?',
      'EUR': r'\bEUR\b|€|\bEUROS?\b',
      'JPY': r'\bJPY\b|¥|\bYEN\b',
      'CNY': r'\bCNY\b|\bRMB\b|\bRENMINBI\b',
      'CHF': r'\bCHF\b|SWISS\s*FRANCS?',
      'INR': r'\bINR\b|₹|\bRUPEES?\b',
      'BHD': r'\bBHD\b',
      'OMR': r'\bOMR\b',
      'JOD': r'\bJOD\b',
      'TND': r'\bTND\b',
      'MAD': r'\bMAD\b',
      'TRY': r'\bTRY\b|₺',
      'SAR': r'\bSAR\b|ر\.س|ريال\s*سعودي',
      'AED': r'\bAED\b|د\.إ|درهم\s*إماراتي',
      'GBP': r'\bGBP\b|£|\bPOUNDS?\b',
      'KWD': r'\bKWD\b|د\.ك',
      'QAR': r'\bQAR\b|ر\.ق',
    };
    for (final entry in rules.entries) {
      if (RegExp(entry.value, caseSensitive: false).hasMatch(text)) {
        return entry.key;
      }
    }
    return 'EGP';
  }

  static _DateValue _extractDate(String text, DateTime today) {
    final patterns = <RegExp>[
      RegExp(r'\b(\d{1,2})/(\d{1,2})/(\d{4})\b'),
      RegExp(r'\b(\d{1,2})-(\d{1,2})-(\d{4})\b'),
      RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b'),
      RegExp(r'\b(\d{1,2})/(\d{1,2})/(\d{2})\b'),
    ];
    for (var i = 0; i < patterns.length; i++) {
      final m = patterns[i].firstMatch(text);
      if (m == null) continue;
      final year = int.parse(m.group(i == 2 ? 1 : 3)!) +
          (i == 3
              ? (int.parse(m.group(3)!) <= 69 ? 2000 : 1900) -
                  int.parse(m.group(3)!)
              : 0);
      final month = int.parse(m.group(2)!);
      final day = int.parse(m.group(i == 2 ? 3 : 1)!);
      final parsed = DateTime(year, month, day);
      if (parsed.year != year || parsed.month != month || parsed.day != day) {
        return _DateValue(
            _day(today),
            'The message date is invalid; today is selected instead.',
            m.start,
            m.end);
      }
      final age = _day(today).difference(parsed).inDays;
      if (parsed.isAfter(_day(today)) || age > 365 * 5) {
        return _DateValue(
          _day(today),
          parsed.isAfter(_day(today))
              ? 'The message date is in the future; today is selected instead.'
              : 'The message date is older than five years; today is selected instead.',
          m.start,
          m.end,
        );
      }
      return _DateValue(_day(parsed), null, m.start, m.end);
    }
    return const _DateValue(null, null, null, null);
  }

  static List<_Candidate> _findAmounts(
      String text, int? dateStart, int? dateEnd) {
    final pattern = RegExp(
      r'(?<![\d])\d{1,3}(?:[,٬.]\d{3})+(?:[.,٫]\d{1,2})?(?![\d])|(?<![\d])\d+(?:[.,٫]\d{1,2})?(?![\d])',
    );
    final timePattern = RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b');
    final result = <_Candidate>[];
    for (final m in pattern.allMatches(text)) {
      if (dateStart != null &&
          dateEnd != null &&
          m.start < dateEnd &&
          m.end > dateStart) {
        continue;
      }
      if (timePattern
          .allMatches(text)
          .any((t) => m.start < t.end && m.end > t.start)) {
        continue;
      }
      final value = _normalizeAmount(m.group(0)!);
      if (value != null) result.add(_Candidate(m.start, m.end, value, 0));
    }
    return result;
  }

  /// With both separators, the last is decimal: 1,500.00 / 1.500,00.
  /// A single separator followed by three digits is a thousands separator.
  static String? _normalizeAmount(String raw) {
    final value = raw.replaceAll('٬', ',').replaceAll('٫', '.');
    final comma = value.lastIndexOf(',');
    final dot = value.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      final decimalAt = comma > dot ? comma : dot;
      final whole =
          value.substring(0, decimalAt).replaceAll(RegExp(r'[,.]'), '');
      final fraction = value.substring(decimalAt + 1);
      if (fraction.isEmpty || fraction.length > 2) return null;
      return [whole, fraction.padRight(2, '0')].join('.');
    }
    final separator = comma >= 0
        ? ','
        : dot >= 0
            ? '.'
            : null;
    if (separator == null) return value;
    final parts = value.split(separator);
    if (parts.length > 2) {
      return parts.skip(1).every((part) => part.length == 3)
          ? parts.join()
          : null;
    }
    if (parts[1].length == 3) return parts.join();
    if (parts[1].isEmpty || parts[1].length > 2) return null;
    return [parts[0], parts[1].padRight(2, '0')].join('.');
  }

  static int? _toPiastres(String value) {
    try {
      final parts = value.split('.');
      final whole = BigInt.parse(parts[0]);
      final fraction =
          BigInt.parse((parts.length > 1 ? parts[1] : '0').padRight(2, '0'));
      final total = whole * BigInt.from(100) + fraction;
      if (total <= BigInt.zero || total > BigInt.from(100000000)) return null;
      return total.toInt();
    } catch (_) {
      return null;
    }
  }

  static String? _extractMerchant(String text) {
    final marker = RegExp(
      r'\b(?:at|to|from)\s+|لدى\s*|إلى\s*|من\s*|عند\s*',
      caseSensitive: false,
    );
    final m = marker.firstMatch(text);
    if (m == null) return null;
    var value = text.substring(m.end);
    if (RegExp(r'^[0-9]{1,2}:[0-9]{2}').hasMatch(value)) return null;
    final stop = RegExp(
      r'\b(?:on|at)\s+\d{1,2}[:/.-]|\b(?:balance|available|ref(?:erence)?|auth(?:orization)?)\b|رصيد|الرصيد\s*المتاح|المتاح|بتاريخ|في\s+\d{1,2}[/.-]\d{1,2}',
      caseSensitive: false,
    ).firstMatch(value);
    if (stop != null) value = value.substring(0, stop.start);
    value = value.replaceAll(
      RegExp(r'\b(?:for|amount)\b.*$|(?:بمبلغ|بقيمة).*$', caseSensitive: false),
      '',
    );
    value = value.replaceAll(
      RegExp(r'^(?:حسابك|بطاقتك|محفظتك).*?(?:لدى|عند)\s*'),
      '',
    );
    value = value.replaceAll(
      RegExp(
          r'\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b.*$|(?:جنيه|ج\.م|جم).*$',
          caseSensitive: false),
      '',
    );
    value = value.replaceAll(RegExp(r'\s+[0-9]+(?:[.,][0-9]{1,2})?\s*
    value = value
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s:,-]+|[\s:,.!-]+$'), '')
        .trim();
    if (value.isEmpty) return null;
    if (value.length > maximumMerchantLength) {
      value = value.substring(0, maximumMerchantLength).trimRight();
    }
    return value.isEmpty ? null : value;
  }
}

class _Candidate {
  const _Candidate(this.start, this.end, this.value, this.score);
  final int start, end, score;
  final String value;
  _Candidate withScore(int value) => _Candidate(start, end, this.value, value);
}

class _DateValue {
  const _DateValue(this.date, this.warning, this.start, this.end);
  final DateTime? date;
  final String? warning;
  final int? start, end;
}
), '');
    value = value
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s:,-]+|[\s:,.!-]+$'), '')
        .trim();
    if (value.isEmpty) return null;
    if (value.length > maximumMerchantLength) {
      value = value.substring(0, maximumMerchantLength).trimRight();
    }
    return value.isEmpty ? null : value;
  }
}

class _Candidate {
  const _Candidate(this.start, this.end, this.value, this.score);
  final int start, end, score;
  final String value;
  _Candidate withScore(int value) => _Candidate(start, end, this.value, value);
}

class _DateValue {
  const _DateValue(this.date, this.warning, this.start, this.end);
  final DateTime? date;
  final String? warning;
  final int? start, end;
}
