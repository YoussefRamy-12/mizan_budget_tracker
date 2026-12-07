import 'package:flutter/foundation.dart';

enum ParsedDirection { expense, income, unknown }

enum ParseConfidence { low, medium, high }

enum ParsedKind { atm, pos, instapay, cardTransfer, unknown }

@immutable
class ParsedMessage {
  ParsedMessage({
    required this.direction,
    required this.amountPiastres,
    required this.currency,
    required this.merchant,
    required this.date,
    required this.confidence,
    required this.kind,
    required List<String> reasons,
  }) : reasons = List.unmodifiable(reasons);

  final ParsedDirection direction;
  final int? amountPiastres;
  final String? currency;
  final String? merchant;
  final DateTime? date;
  final ParseConfidence confidence;
  final ParsedKind kind;
  final List<String> reasons;
}

/// Rules-based on-device parser. Numeric dates are day-first. Yearless dd/MM
/// uses this year, or the previous year when that date is still in the future.
abstract final class BankMessageParser {
  static const maximumInputLength = 2000;
  static const maximumMerchantLength = 64;

  /// Canonical API: returns one result per independently recognizable
  /// transaction line. Otherwise the complete paste is treated as one message.
  static List<ParsedMessage> parseMessages(
    String input, {
    required DateTime Function() clock,
  }) {
    try {
      if (input.trim().isEmpty) return [_empty('No message was provided.')];
      if (input.length > maximumInputLength) {
        return [_empty('Message is too long. Paste up to 2,000 characters.')];
      }
      final displayInput = _normalize(input, foldArabic: false);
      final lines = displayInput
          .split(RegExp(r'\r?\n'))
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      if (lines.length > 1 &&
          lines.every((line) =>
              _looksLikeTransaction(_normalize(line), _day(clock())))) {
        return lines.map((line) => _parseOne(line, clock())).toList();
      }
      return [_parseOne(displayInput, clock())];
    } catch (_) {
      return [
        _empty(
            'The message could not be read safely. Enter the details manually.')
      ];
    }
  }

  /// Compatibility accessor for the existing single-item confirmation dialog.
  /// Multi-message callers must use [parseMessages].
  static ParsedMessage parse(
    String input, {
    required DateTime Function() clock,
  }) =>
      parseMessages(input, clock: clock).first;

  static bool _looksLikeTransaction(String text, DateTime today) {
    if (_direction(text) == ParsedDirection.unknown) {
      return false;
    }
    final safe = _redactLongNumbers(text);
    final date = _extractDate(safe, today);
    for (final candidate in _findAmounts(safe, date.start, date.end)) {
      if (_isBalanceAmount(safe, candidate) ||
          _isHotlineAmount(safe, candidate)) {
        continue;
      }
      final currency = _hasAdjacentCurrencyMarker(safe, candidate);
      final amountWord = _hasAmountKeyword(safe, candidate);
      if (candidate.digitsOnly.length <= 5 &&
          !candidate.hasDecimal &&
          !currency &&
          !amountWord) {
        continue;
      }
      return true;
    }
    return false;
  }

  static ParsedMessage _parseOne(String input, DateTime clockValue) {
    try {
      final today = _day(clockValue);
      final displaySafe =
          _redactLongNumbers(_normalize(input, foldArabic: false));
      final normalized = _normalize(input);
      final safe = _redactLongNumbers(normalized);
      final reasons = <String>[];
      if (safe != normalized) {
        reasons.add(
            'Long card, account, terminal, or reference digits were excluded for privacy.');
      }
      final lower = safe.toLowerCase();

      final security = RegExp(
        r'\botp\b|verification\s+code|verify\s+your|login\s+alert|new\s+login|sign[\s-]?in\s+alert|رمز\s*التحقق|كود\s*(?:التحقق|التفعيل)|محاوله\s*تسجيل\s*الدخول',
      ).hasMatch(lower);
      final promotion = RegExp(
        r'(?:%|\bpromo(?:tion)?\b|\boffer\b|\bdiscount\b|\bcoupon\b|عرض|كوبون|خصم\s*\d+\s*%|\d+\s*%\s*خصم)',
      ).hasMatch(lower);
      if (security || promotion) {
        return ParsedMessage(
          direction: ParsedDirection.unknown,
          amountPiastres: null,
          currency: _currency(safe),
          merchant: null,
          date: null,
          confidence: ParseConfidence.low,
          kind: _kind(safe),
          reasons: [
            ...reasons,
            security
                ? 'This looks like a verification or login message, not a transaction.'
                : 'This looks like a promotion or discount, not a transaction.',
          ],
        );
      }

      final direction = _direction(lower);
      if (direction == ParsedDirection.unknown) {
        reasons.add(
            'The message does not clearly identify money going out or coming in.');
      }
      final currency = _currency(safe);
      final date = _extractDate(safe, today);
      if (date.warning != null) reasons.add(date.warning!);

      final eligible = <_Candidate>[];
      for (final candidate in _findAmounts(safe, date.start, date.end)) {
        if (_isBalanceAmount(safe, candidate) ||
            _isHotlineAmount(safe, candidate)) {
          continue;
        }
        final currencyNear = _hasAdjacentCurrencyMarker(safe, candidate);
        final amountKeyword = _hasAmountKeyword(lower, candidate);
        final transactionNear = _hasTransactionVerb(
          lower.substring(
            _lastClauseBoundary(lower, candidate.start),
            candidate.end,
          ),
        );
        final bareShort = candidate.digitsOnly.length <= 5 &&
            !candidate.hasDecimal &&
            !currencyNear &&
            !amountKeyword;
        if (bareShort) continue;
        eligible.add(candidate.withScore(
          (transactionNear ? 2 : 0) +
              (currencyNear ? 2 : 0) +
              (amountKeyword ? 2 : 0),
        ));
      }

      int? amount;
      var amountOutOfRange = false;
      var ambiguous = false;
      if (eligible.length == 1) {
        // One eligible amount is definitive after balance/hotline exclusion.
        amount = _toPiastres(eligible.single.value);
        amountOutOfRange = amount == null;
      } else if (eligible.length > 1) {
        // Multiple candidates need a unique local transaction/currency signal.
        eligible.sort((a, b) => b.score.compareTo(a.score));
        final best = eligible.first;
        ambiguous = eligible[1].score == best.score;
        if (ambiguous) {
          reasons.add(
              'Several amounts look equally plausible; enter the transaction amount manually.');
        } else {
          amount = _toPiastres(best.value);
          amountOutOfRange = amount == null;
        }
      }
      if (amount == null && !ambiguous) {
        reasons.add(
          eligible.isEmpty
              ? 'No unambiguous transaction amount was found.'
              : 'The amount is outside the supported EGP range; enter it manually.',
        );
      }
      if (currency != 'EGP' && amount != null) {
        amount = null;
        reasons.add(
            'The message uses $currency. Enter the EGP amount yourself; no conversion was made.');
      }

      final kind = _kind(safe);
      // Merchant cleanup is presentation-only; it never changes the amount
      // candidate set or the selection decisions made above.
      final merchant = _extractMerchant(displaySafe, direction, kind);
      if (merchant == null) {
        reasons.add(
            'Merchant or counterparty could not be identified; you can enter a note.');
      }
      final hasAmountCandidate = eligible.isNotEmpty;
      final cardDigitsWereRedacted = RegExp(
        r'\bcard\b[^.!?]{0,32}(?:\d[ -]?){7,}\d',
        caseSensitive: false,
      ).hasMatch(normalized);
      final confidence = direction == ParsedDirection.unknown ||
              ambiguous ||
              !hasAmountCandidate
          ? ParseConfidence.low
          : date.warning != null ||
                  currency != 'EGP' ||
                  amountOutOfRange ||
                  (kind == ParsedKind.pos && merchant == null) ||
                  cardDigitsWereRedacted
              ? ParseConfidence.medium
              : ParseConfidence.high;

      return ParsedMessage(
        direction: direction,
        amountPiastres: amount,
        currency: currency,
        merchant: merchant,
        date: date.date ??
            (kind == ParsedKind.pos &&
                    RegExp(r'you have made a purchase|purchase\s+for',
                            caseSensitive: false)
                        .hasMatch(safe)
                ? today
                : null),
        confidence: confidence,
        kind: kind,
        reasons: reasons,
      );
    } catch (_) {
      return _empty(
          'The message could not be read safely. Enter the details manually.');
    }
  }

  static ParsedDirection _direction(String text) {
    final debit = RegExp(
      r'\b(?:debited(?:\s+by)?|debit|purchase(?:d)?(?:\s+for)?|paid|payment|withdrawal|withdrawn|spent|charged)\b|تم\s*(?:خصم|تنفيذ\s*تحويل)|خصم\s*من\s*حسابك|شراء|سحب|دفع|من\s*بطاقتكم',
    ).hasMatch(text);
    final credit = RegExp(
      r'\b(?:credited(?:\s+with)?|credit|has\s+been\s+credited\s+with|received|deposited|deposit|incoming\s+transfer)\b|تم\s*اضافه|ايداع|استلام|تحويل\s*وارد',
    ).hasMatch(text);
    if (debit == credit) return ParsedDirection.unknown;
    return debit ? ParsedDirection.expense : ParsedDirection.income;
  }

  static int _lastClauseBoundary(String text, int before) {
    final prefix = text.substring(0, before);
    final boundaries = RegExp(r'[.!?;،\n]').allMatches(prefix).toList();
    return boundaries.isEmpty ? 0 : boundaries.last.end;
  }

  static bool _hasTransactionVerb(String text) => RegExp(
        r'\b(?:debited|debit|purchase|purchased|paid|payment|withdrawal|withdrawn|spent|charged|credited|credit|received|deposited|deposit|transfer)\b|تم\s*(?:خصم|تنفيذ\s*تحويل|اضافه)|خصم|شراء|سحب|دفع|ايداع|استلام|تحويل',
      ).hasMatch(text);

  static ParsedMessage _empty(String reason) => ParsedMessage(
        direction: ParsedDirection.unknown,
        amountPiastres: null,
        currency: null,
        merchant: null,
        date: null,
        confidence: ParseConfidence.low,
        kind: ParsedKind.unknown,
        reasons: [reason],
      );

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _normalize(String value, {bool foldArabic = true}) {
    final out = StringBuffer();
    for (final rune in value.runes) {
      var current = rune;
      if (current >= 0x0660 && current <= 0x0669) {
        current = 0x30 + current - 0x0660;
      } else if (current >= 0x06F0 && current <= 0x06F9) {
        current = 0x30 + current - 0x06F0;
      }
      if ((current >= 0x064B && current <= 0x065F) || current == 0x0640) {
        continue;
      }
      if (foldArabic) {
        switch (current) {
          case 0x0623:
          case 0x0625:
          case 0x0622:
            current = 0x0627;
            break;
          case 0x0649:
            current = 0x064A;
            break;
          case 0x0629:
            current = 0x0647;
            break;
        }
      }
      out.writeCharCode(current);
    }
    return out.toString();
  }

  static String _redactLongNumbers(String text) {
    final dates = <String>[];
    final protected = text.replaceAllMapped(
      RegExp(r'(?<!\d)(?:\d{1,2}-\d{1,2}-\d{4}|\d{4}-\d{1,2}-\d{1,2})(?!\d)'),
      (match) {
        dates.add(match.group(0)!);
        return 'ZZZDATE${dates.length}ZZZ';
      },
    );
    final longNumber = RegExp(r'(?<!\d)(?:\d[ -]?){7,}\d(?!\d)');
    final amountPrefix = RegExp(
      r'(?:\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b|جنيه|ج\.م|جم|[$€£¥₹]|\b(?:amount|for|debited\s+by|credited\s+with|purchase\s+for)\b|بمبلغ|مبلغ)\s*[:=–-]?\s*$',
      caseSensitive: false,
    );
    final amountSuffix = RegExp(
      r'^\s*(?:\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b|جنيه|ج\.م|جم|[$€£¥₹])',
      caseSensitive: false,
    );
    final redacted = protected.replaceAllMapped(longNumber, (match) {
      final before = protected.substring(
        (match.start - 40).clamp(0, protected.length),
        match.start,
      );
      final after = protected.substring(
        match.end,
        (match.end + 20).clamp(0, protected.length),
      );
      // Keep long numeric values only when explicitly attached to an amount
      // keyword/currency. Unlabelled card/account/reference runs stay redacted.
      if (amountPrefix.hasMatch(before) || amountSuffix.hasMatch(after)) {
        return match.group(0)!;
      }
      return ' ';
    });
    var restored = redacted;
    for (var i = 0; i < dates.length; i++) {
      restored = restored.replaceAll(
        'ZZZDATE${i + 1}ZZZ',
        dates[i],
      );
    }
    return restored;
  }

  static String _currency(String text) {
    const rules = <String, String>{
      'CAD': r'\bCAD\b|C\$',
      'AUD': r'\bAUD\b|A\$',
      'SGD': r'\bSGD\b|S\$',
      'HKD': r'\bHKD\b|HK\$',
      'NZD': r'\bNZD\b|NZ\$',
      'USD': r'\bUSD\b|\$|US\s*dollars?',
      'EUR': r'\bEUR\b|€|\beuros?\b',
      'JPY': r'\bJPY\b|¥|\byen\b',
      'CNY': r'\bCNY\b|\bRMB\b|\brenminbi\b',
      'CHF': r'\bCHF\b|swiss\s*francs?',
      'INR': r'\bINR\b|₹|\brupees?\b',
      'BHD': r'\bBHD\b',
      'OMR': r'\bOMR\b',
      'JOD': r'\bJOD\b',
      'TND': r'\bTND\b',
      'MAD': r'\bMAD\b',
      'TRY': r'\bTRY\b|₺',
      'SAR': r'\bSAR\b|ر\.س|ريال\s*سعودي',
      'AED': r'\bAED\b|د\.إ|درهم\s*إماراتي',
      'GBP': r'\bGBP\b|£|\bpounds?\b',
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

  static bool _hasCurrencyMarker(String text) => RegExp(
        r'\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b|جنيه|ج\.م|جم|€|£|¥|₹|\$',
        caseSensitive: false,
      ).hasMatch(text);

  static bool _isBalanceAmount(String text, _Candidate candidate) {
    // Associate a balance label with only the first numeric value immediately
    // following its permitted label/value bridge. No character-distance
    // window is used, and numbers after intervening prose are never excluded.
    final keywords = RegExp(
      r'account\s+available\s+balance|available\s+balance|balance|available\s+now|available|الرصيد\s+المتاح|الرصيد\s+الحالي|رصيد(?:ك|كم|ه|ها)?|المتاح',
      caseSensitive: false,
    );
    final bridge = RegExp(
      r'\s*(?:(?:is|now)\s*)?(?:(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY|جنيه|ج\.م|جم|[$€£¥₹])\s*)?(?:[:=–-]\s*)?',
      caseSensitive: false,
    );

    for (final keyword in keywords.allMatches(text)) {
      final valueStart = bridge.matchAsPrefix(text, keyword.end);
      if (valueStart != null &&
          valueStart.end == candidate.start) {
        return true;
      }
    }
    return false;
  }

  static bool _hasAdjacentCurrencyMarker(
    String text,
    _Candidate candidate,
  ) {
    const marker =
        r'(?:\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b|جنيه|ج\.م|جم|€|£|¥|₹|\$)';
    final before = text.substring(
      (candidate.start - 24).clamp(0, text.length),
      candidate.start,
    );
    final after = text.substring(
      candidate.end,
      (candidate.end + 24).clamp(0, text.length),
    );
    return RegExp('${marker}\\s*' + r'$', caseSensitive: false).hasMatch(before) ||
        RegExp(r'^\s*' + marker, caseSensitive: false).hasMatch(after);
  }

  static bool _hasAmountKeyword(String text, _Candidate candidate) {
    final start = _lastClauseBoundary(text, candidate.start);
    final prefix = text.substring(start, candidate.start);
    return RegExp(
      r'\b(?:amount|for|debited\s+by|credited\s+with|purchase\s+for)\b|بمبلغ|مبلغ',
      caseSensitive: false,
    ).hasMatch(prefix);
  }

  static bool _isHotlineAmount(String text, _Candidate candidate) {
    final start = (candidate.start - 28).clamp(0, text.length);
    return RegExp(r'\b(?:call|hotline|phone)\b|اتصل|اتصال')
        .hasMatch(text.substring(start, candidate.start).toLowerCase());
  }

  static _DateValue _extractDate(String text, DateTime today) {
    final patterns = <RegExp>[
      RegExp(r'(?<!\d)(\d{1,2})/(\d{1,2})/(\d{4})(?!\d)'),
      RegExp(r'(?<!\d)(\d{1,2})-(\d{1,2})-(\d{4})(?!\d)'),
      RegExp(r'(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)'),
      RegExp(r'(?<!\d)(\d{1,2})/(\d{1,2})/(\d{2})(?!\d)'),
      RegExp(r'(?<!\d)(\d{1,2})/(\d{1,2})(?![/\d])'),
    ];
    for (var i = 0; i < patterns.length; i++) {
      final m = patterns[i].firstMatch(text);
      if (m == null) continue;
      final day = int.parse(m.group(i == 2 ? 3 : 1)!);
      final month = int.parse(m.group(2)!);
      final shortOrFullYear = i == 2
          ? int.parse(m.group(1)!)
          : i == 4
              ? today.year
              : int.parse(m.group(3)!);
      final year = i == 2 || i == 4
          ? shortOrFullYear
          : i == 3
              ? (shortOrFullYear <= 69 ? 2000 : 1900) + shortOrFullYear
              : shortOrFullYear;
      var parsed = DateTime(year, month, day);
      if (parsed.year != year || parsed.month != month || parsed.day != day) {
        return _DateValue(
            _day(today),
            'The message date is invalid; today is selected instead.',
            m.start,
            m.end);
      }
      if (i == 4 && parsed.isAfter(today)) {
        parsed = DateTime(today.year - 1, month, day);
      }
      final age = _day(today).difference(parsed).inDays;
      if (parsed.isAfter(today) || age > 365 * 5) {
        return _DateValue(
          _day(today),
          parsed.isAfter(today)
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
      r'(?<![\dA-Za-z*])\d{1,3}(?:[,٬.]\d{3})+(?:[.,٫]\d{1,2})?(?![\dA-Za-z])|(?<![\dA-Za-z*])\d+(?:[.,٫]\d{1,2})?(?![\dA-Za-z])',
    );
    final time = RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b');
    final result = <_Candidate>[];
    for (final m in pattern.allMatches(text)) {
      if (dateStart != null &&
          dateEnd != null &&
          m.start < dateEnd &&
          m.end > dateStart) {
        continue;
      }
      if (time
          .allMatches(text)
          .any((t) => m.start < t.end && m.end > t.start)) {
        continue;
      }
      final raw = m.group(0)!;
      final normalized = _normalizeAmount(raw);
      if (normalized != null) {
        result.add(_Candidate(
            m.start,
            m.end,
            normalized,
            0,
            raw.replaceAll(RegExp(r'\D'), ''),
            RegExp(r'[.,٫٬]').hasMatch(raw)));
      }
    }
    return result;
  }

  /// Last separator is decimal when both occur (1,500.00 / 1.500,00).
  /// One separator followed by exactly three digits is a thousands separator.
  static String? _normalizeAmount(String raw) {
    final value = raw.replaceAll('٬', ',').replaceAll('٫', '.');
    final comma = value.lastIndexOf(',');
    final dot = value.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      final at = comma > dot ? comma : dot;
      final whole = value.substring(0, at).replaceAll(RegExp(r'[,.]'), '');
      final fraction = value.substring(at + 1);
      if (fraction.isEmpty || fraction.length > 2) return null;
      return '$whole.${fraction.padRight(2, '0')}';
    }
    final separator = comma >= 0
        ? ','
        : dot >= 0
            ? '.'
            : null;
    if (separator == null) return value;
    final parts = value.split(separator);
    if (parts.length > 2) {
      return parts.skip(1).every((p) => p.length == 3) ? parts.join() : null;
    }
    if (parts[1].length == 3) return parts.join();
    if (parts[1].isEmpty || parts[1].length > 2) return null;
    return '${parts[0]}.${parts[1].padRight(2, '0')}';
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

  static String? _extractMerchant(
    String text,
    ParsedDirection direction,
    ParsedKind kind,
  ) {
    final markers = direction == ParsedDirection.income
        ? RegExp(r'\bfrom\s+|\bat\s+|من\s*|لدى\s*', caseSensitive: false)
        : kind == ParsedKind.atm
            ? RegExp(
                r'\b(?:to|at)\s+|from\s+(?=ATM\b)|من\s*(?=ATM\b)|لدى\s*|إلى\s*|الي\s*|عند\s*|\bon\s+',
                caseSensitive: false)
            : RegExp(r'\b(?:to|at)\s+|لدى\s*|إلى\s*|الي\s*|عند\s*|من\s*',
                caseSensitive: false);
    for (final marker in markers.allMatches(text)) {
      var value = text.substring(marker.end);
      if (RegExp(
              r'^(?:your\s+account|your\s+card|account|card|بطاقة|بطاقه|بطاقتكم|حساب)')
          .hasMatch(value.toLowerCase())) {
        continue;
      }
      final stops = <RegExp>[
        RegExp(
            r'رقم\s*مرجعي|\bref(?:erence)?\b|\bday\b|يوم|الساعه|الساعة|account\s+available\s+balance|للمزيد|for\s+more\s+info|\bcall\b|hotline',
            caseSensitive: false),
        RegExp(
            r'\bon\s+(?=\d{1,2}[/.-]\d{1,2})|\b\d{1,2}/\d{1,2}(?:/\d{2,4})?\b|\b\d{1,2}-\d{1,2}-\d{2,4}\b|\b\d{4}-\d{1,2}-\d{1,2}\b|\b\d{1,2}:\d{2}(?::\d{2})?\b'),
        RegExp(
            r'\b(?:balance|available\s+now|available)\b|الرصيد\s+المتاح|الرصيد\s+الحالي|رصيد|المتاح',
            caseSensitive: false),
        RegExp(
            r'\bfor\s+(?=(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|جنيه|ج\.م|جم|\d))',
            caseSensitive: false),
        RegExp(r'بمبلغ\s*\d|مبلغ\s*\d'),
        RegExp(
            r'\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\s*\d|\d+(?:[.,]\d{1,3})?\s*(?:EGP|LE|جنيه|ج\.م|جم)',
            caseSensitive: false),
        RegExp(r'[.!?;،](?:\s|$)'),
      ];
      var stop = value.length;
      for (final pattern in stops) {
        final match = pattern.firstMatch(value);
        if (match != null && match.start < stop) stop = match.start;
      }
      value = value.substring(0, stop);
      value = value.replaceAll(
          RegExp(
              r'\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b.*$',
              caseSensitive: false),
          '');
      value = value.replaceAll(RegExp(r'(?:جنيه|ج\.م|جم).*$'), '');
      value = value.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (value.contains('*') && value.indexOf('*') == value.lastIndexOf('*')) {
        final star = value.indexOf('*');
        if (star > 0 && star < value.length - 1) {
          value = value.substring(star + 1);
        }
      }
      value = value.replaceAll(RegExp(r'(?<!\d)(?:\d[ -]?){7,}\d(?!\d)'), ' ');
      value = value.replaceAll(RegExp(r'\s+[A-Z]{2}\.?$'), '');
      value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
      value = value.replaceAll(RegExp(r'^[\s:,-]+|[\s:,.!;-]+$'), '').trim();
      if (value.isEmpty) return null;
      if (value.length > maximumMerchantLength) {
        value = value.substring(0, maximumMerchantLength).trimRight();
      }
      return value.isEmpty ? null : value;
    }
    return null;
  }

  static ParsedKind _kind(String text) {
    if (RegExp(r'\bATM\b', caseSensitive: false).hasMatch(text)) {
      return ParsedKind.atm;
    }
    if (RegExp(r'\bIPN\b|instapay', caseSensitive: false).hasMatch(text)) {
      return ParsedKind.instapay;
    }
    if (RegExp(r'بطاقه|بطاقتكم').hasMatch(text) &&
        RegExp(r'تحويل').hasMatch(text)) {
      return ParsedKind.cardTransfer;
    }
    if (RegExp(r'\bPOS\b|purchase|debit\s+card', caseSensitive: false)
        .hasMatch(text)) {
      return ParsedKind.pos;
    }
    return ParsedKind.unknown;
  }
}

class _Candidate {
  const _Candidate(this.start, this.end, this.value, this.score,
      this.digitsOnly, this.hasDecimal);
  final int start;
  final int end;
  final int score;
  final String value;
  final String digitsOnly;
  final bool hasDecimal;
  _Candidate withScore(int score) =>
      _Candidate(start, end, value, score, digitsOnly, hasDecimal);
}

class _DateValue {
  const _DateValue(this.date, this.warning, this.start, this.end);
  final DateTime? date;
  final String? warning;
  final int? start;
  final int? end;
}
, caseSensitive: false).hasMatch(before) ||
        RegExp('^\\s*$marker', caseSensitive: false).hasMatch(after);
  }

  static bool _hasAmountKeyword(String text, _Candidate candidate) {
    final start = _lastClauseBoundary(text, candidate.start);
    final prefix = text.substring(start, candidate.start);
    return RegExp(
      r'\b(?:amount|for|debited\s+by|credited\s+with|purchase\s+for)\b|بمبلغ|مبلغ',
      caseSensitive: false,
    ).hasMatch(prefix);
  }

  static bool _isHotlineAmount(String text, _Candidate candidate) {
    final start = (candidate.start - 28).clamp(0, text.length);
    return RegExp(r'\b(?:call|hotline|phone)\b|اتصل|اتصال')
        .hasMatch(text.substring(start, candidate.start).toLowerCase());
  }

  static _DateValue _extractDate(String text, DateTime today) {
    final patterns = <RegExp>[
      RegExp(r'(?<!\d)(\d{1,2})/(\d{1,2})/(\d{4})(?!\d)'),
      RegExp(r'(?<!\d)(\d{1,2})-(\d{1,2})-(\d{4})(?!\d)'),
      RegExp(r'(?<!\d)(\d{4})-(\d{1,2})-(\d{1,2})(?!\d)'),
      RegExp(r'(?<!\d)(\d{1,2})/(\d{1,2})/(\d{2})(?!\d)'),
      RegExp(r'(?<!\d)(\d{1,2})/(\d{1,2})(?![/\d])'),
    ];
    for (var i = 0; i < patterns.length; i++) {
      final m = patterns[i].firstMatch(text);
      if (m == null) continue;
      final day = int.parse(m.group(i == 2 ? 3 : 1)!);
      final month = int.parse(m.group(2)!);
      final shortOrFullYear = i == 2
          ? int.parse(m.group(1)!)
          : i == 4
              ? today.year
              : int.parse(m.group(3)!);
      final year = i == 2 || i == 4
          ? shortOrFullYear
          : i == 3
              ? (shortOrFullYear <= 69 ? 2000 : 1900) + shortOrFullYear
              : shortOrFullYear;
      var parsed = DateTime(year, month, day);
      if (parsed.year != year || parsed.month != month || parsed.day != day) {
        return _DateValue(
            _day(today),
            'The message date is invalid; today is selected instead.',
            m.start,
            m.end);
      }
      if (i == 4 && parsed.isAfter(today)) {
        parsed = DateTime(today.year - 1, month, day);
      }
      final age = _day(today).difference(parsed).inDays;
      if (parsed.isAfter(today) || age > 365 * 5) {
        return _DateValue(
          _day(today),
          parsed.isAfter(today)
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
      r'(?<![\dA-Za-z*])\d{1,3}(?:[,٬.]\d{3})+(?:[.,٫]\d{1,2})?(?![\dA-Za-z])|(?<![\dA-Za-z*])\d+(?:[.,٫]\d{1,2})?(?![\dA-Za-z])',
    );
    final time = RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b');
    final result = <_Candidate>[];
    for (final m in pattern.allMatches(text)) {
      if (dateStart != null &&
          dateEnd != null &&
          m.start < dateEnd &&
          m.end > dateStart) {
        continue;
      }
      if (time
          .allMatches(text)
          .any((t) => m.start < t.end && m.end > t.start)) {
        continue;
      }
      final raw = m.group(0)!;
      final normalized = _normalizeAmount(raw);
      if (normalized != null) {
        result.add(_Candidate(
            m.start,
            m.end,
            normalized,
            0,
            raw.replaceAll(RegExp(r'\D'), ''),
            RegExp(r'[.,٫٬]').hasMatch(raw)));
      }
    }
    return result;
  }

  /// Last separator is decimal when both occur (1,500.00 / 1.500,00).
  /// One separator followed by exactly three digits is a thousands separator.
  static String? _normalizeAmount(String raw) {
    final value = raw.replaceAll('٬', ',').replaceAll('٫', '.');
    final comma = value.lastIndexOf(',');
    final dot = value.lastIndexOf('.');
    if (comma >= 0 && dot >= 0) {
      final at = comma > dot ? comma : dot;
      final whole = value.substring(0, at).replaceAll(RegExp(r'[,.]'), '');
      final fraction = value.substring(at + 1);
      if (fraction.isEmpty || fraction.length > 2) return null;
      return '$whole.${fraction.padRight(2, '0')}';
    }
    final separator = comma >= 0
        ? ','
        : dot >= 0
            ? '.'
            : null;
    if (separator == null) return value;
    final parts = value.split(separator);
    if (parts.length > 2) {
      return parts.skip(1).every((p) => p.length == 3) ? parts.join() : null;
    }
    if (parts[1].length == 3) return parts.join();
    if (parts[1].isEmpty || parts[1].length > 2) return null;
    return '${parts[0]}.${parts[1].padRight(2, '0')}';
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

  static String? _extractMerchant(
    String text,
    ParsedDirection direction,
    ParsedKind kind,
  ) {
    final markers = direction == ParsedDirection.income
        ? RegExp(r'\bfrom\s+|\bat\s+|من\s*|لدى\s*', caseSensitive: false)
        : kind == ParsedKind.atm
            ? RegExp(
                r'\b(?:to|at)\s+|from\s+(?=ATM\b)|من\s*(?=ATM\b)|لدى\s*|إلى\s*|الي\s*|عند\s*|\bon\s+',
                caseSensitive: false)
            : RegExp(r'\b(?:to|at)\s+|لدى\s*|إلى\s*|الي\s*|عند\s*|من\s*',
                caseSensitive: false);
    for (final marker in markers.allMatches(text)) {
      var value = text.substring(marker.end);
      if (RegExp(
              r'^(?:your\s+account|your\s+card|account|card|بطاقة|بطاقه|بطاقتكم|حساب)')
          .hasMatch(value.toLowerCase())) {
        continue;
      }
      final stops = <RegExp>[
        RegExp(
            r'رقم\s*مرجعي|\bref(?:erence)?\b|\bday\b|يوم|الساعه|الساعة|account\s+available\s+balance|للمزيد|for\s+more\s+info|\bcall\b|hotline',
            caseSensitive: false),
        RegExp(
            r'\bon\s+(?=\d{1,2}[/.-]\d{1,2})|\b\d{1,2}/\d{1,2}(?:/\d{2,4})?\b|\b\d{1,2}-\d{1,2}-\d{2,4}\b|\b\d{4}-\d{1,2}-\d{1,2}\b|\b\d{1,2}:\d{2}(?::\d{2})?\b'),
        RegExp(
            r'\b(?:balance|available\s+now|available)\b|الرصيد\s+المتاح|الرصيد\s+الحالي|رصيد|المتاح',
            caseSensitive: false),
        RegExp(
            r'\bfor\s+(?=(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|جنيه|ج\.م|جم|\d))',
            caseSensitive: false),
        RegExp(r'بمبلغ\s*\d|مبلغ\s*\d'),
        RegExp(
            r'\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\s*\d|\d+(?:[.,]\d{1,3})?\s*(?:EGP|LE|جنيه|ج\.م|جم)',
            caseSensitive: false),
        RegExp(r'[.!?;،](?:\s|$)'),
      ];
      var stop = value.length;
      for (final pattern in stops) {
        final match = pattern.firstMatch(value);
        if (match != null && match.start < stop) stop = match.start;
      }
      value = value.substring(0, stop);
      value = value.replaceAll(
          RegExp(
              r'\b(?:EGP|LE|USD|EUR|SAR|AED|GBP|KWD|QAR|CAD|AUD|SGD|HKD|NZD|JPY|CNY|CHF|INR|BHD|OMR|JOD|TND|MAD|TRY)\b.*$',
              caseSensitive: false),
          '');
      value = value.replaceAll(RegExp(r'(?:جنيه|ج\.م|جم).*$'), '');
      value = value.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (value.contains('*') && value.indexOf('*') == value.lastIndexOf('*')) {
        final star = value.indexOf('*');
        if (star > 0 && star < value.length - 1) {
          value = value.substring(star + 1);
        }
      }
      value = value.replaceAll(RegExp(r'(?<!\d)(?:\d[ -]?){7,}\d(?!\d)'), ' ');
      value = value.replaceAll(RegExp(r'\s+[A-Z]{2}\.?$'), '');
      value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
      value = value.replaceAll(RegExp(r'^[\s:,-]+|[\s:,.!;-]+$'), '').trim();
      if (value.isEmpty) return null;
      if (value.length > maximumMerchantLength) {
        value = value.substring(0, maximumMerchantLength).trimRight();
      }
      return value.isEmpty ? null : value;
    }
    return null;
  }

  static ParsedKind _kind(String text) {
    if (RegExp(r'\bATM\b', caseSensitive: false).hasMatch(text)) {
      return ParsedKind.atm;
    }
    if (RegExp(r'\bIPN\b|instapay', caseSensitive: false).hasMatch(text)) {
      return ParsedKind.instapay;
    }
    if (RegExp(r'بطاقه|بطاقتكم').hasMatch(text) &&
        RegExp(r'تحويل').hasMatch(text)) {
      return ParsedKind.cardTransfer;
    }
    if (RegExp(r'\bPOS\b|purchase|debit\s+card', caseSensitive: false)
        .hasMatch(text)) {
      return ParsedKind.pos;
    }
    return ParsedKind.unknown;
  }
}

class _Candidate {
  const _Candidate(this.start, this.end, this.value, this.score,
      this.digitsOnly, this.hasDecimal);
  final int start;
  final int end;
  final int score;
  final String value;
  final String digitsOnly;
  final bool hasDecimal;
  _Candidate withScore(int score) =>
      _Candidate(start, end, value, score, digitsOnly, hasDecimal);
}

class _DateValue {
  const _DateValue(this.date, this.warning, this.start, this.end);
  final DateTime? date;
  final String? warning;
  final int? start;
  final int? end;
}
