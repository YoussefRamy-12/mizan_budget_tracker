import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/transactions/domain/services/quick_add_amount_parser.dart';

void main() {
  group('QuickAddAmountParser', () {
    test('parses Latin digits and decimal point exactly', () {
      expect(QuickAddAmountParser.parse('125'), 12500);
      expect(QuickAddAmountParser.parse('125.4'), 12540);
      expect(QuickAddAmountParser.parse('125.45'), 12545);
    });

    test('parses decimal comma and Arabic decimal separator', () {
      expect(QuickAddAmountParser.parse('12,50'), 1250);
      expect(QuickAddAmountParser.parse('١٢٫٥٠'), 1250);
      expect(QuickAddAmountParser.parse('۱۲٫۵'), 1250);
    });

    test(
        'parses lone comma as grouping only with exactly three trailing digits',
        () {
      expect(QuickAddAmountParser.parse('1,500'), 150000);
      expect(QuickAddAmountParser.parse('12,000'), 1200000);
      expect(QuickAddAmountParser.parse('1,5'), 150);
      expect(QuickAddAmountParser.parse('1,50'), 1500);
    });

    test('preserves mixed grouping and decimal conventions', () {
      expect(QuickAddAmountParser.parse('1,500.00'), 150000);
      expect(QuickAddAmountParser.parse('1.500,00'), 150000);
      expect(QuickAddAmountParser.parse('1,000,000'), 100000000);
      expect(
        () => QuickAddAmountParser.parse('1,000,000.01'),
        throwsFormatException,
      );
    });

    test('accepts Arabic thousands separator and Arabic-Indic digits', () {
      expect(QuickAddAmountParser.parse('١٬٥٠٠'), 150000);
      expect(QuickAddAmountParser.parse('۱۲٬۰۰۰'), 1200000);
      expect(QuickAddAmountParser.parse('١٬٥٠٠٫٠٠'), 150000);
    });

    test('rejects a third decimal instead of rounding', () {
      expect(() => QuickAddAmountParser.parse('1.239'), throwsFormatException);
      expect(() => QuickAddAmountParser.parse('١٫٢٣٩'), throwsFormatException);
    });

    test('rejects empty, zero, negative, and malformed input', () {
      for (final input in ['', '   ', '0', '0.00', '-1', '+1', '.5', '1.']) {
        expect(() => QuickAddAmountParser.parse(input), throwsFormatException,
            reason: 'input: $input');
      }
    });

    test('enforces the documented EGP 1,000,000 maximum', () {
      expect(QuickAddAmountParser.parse('1000000'), 100000000);
      expect(
        () => QuickAddAmountParser.parse('1000000.01'),
        throwsFormatException,
      );
    });
  });
}
