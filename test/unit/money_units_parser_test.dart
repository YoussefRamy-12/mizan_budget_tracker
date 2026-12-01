import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/money/money_units.dart';

void main() {
  group('MoneyUnits.parseEgp', () {
    test('parses decimal comma as fractional EGP', () {
      expect(MoneyUnits.parseEgp('12,50'), 1250);
      expect(MoneyUnits.parseEgp('0,30'), 30);
      expect(MoneyUnits.parseEgp('1.234,50'), 123450);
    });

    test('preserves dot decimals and grouped thousands', () {
      expect(MoneyUnits.parseEgp('12.50'), 1250);
      expect(MoneyUnits.parseEgp('1,234.50'), 123450);
      expect(MoneyUnits.parseEgp('1,250'), 125000);
      expect(MoneyUnits.parseEgp('1,234,567'), 123456700);
    });

    test('rejects malformed values', () {
      expect(() => MoneyUnits.parseEgp('12,5,0'), throwsFormatException);
      expect(() => MoneyUnits.parseEgp(''), throwsFormatException);
    });
  });
}
