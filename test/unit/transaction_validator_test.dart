import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/domain/validation/transaction_validator.dart';

void main() {
  group('TransactionValidator', () {
    test('validateAmount accepts valid numbers', () {
      expect(TransactionValidator.validateAmount('50'), isNull);
      expect(TransactionValidator.validateAmount('120.75'), isNull);
      expect(TransactionValidator.validateAmount('1,500.50'), isNull);
      expect(TransactionValidator.validateAmount(' 200 '), isNull);
    });

    test('validateAmount rejects empty or whitespace input', () {
      expect(
          TransactionValidator.validateAmount(null), 'Please enter an amount');
      expect(TransactionValidator.validateAmount(''), 'Please enter an amount');
      expect(
          TransactionValidator.validateAmount('   '), 'Please enter an amount');
    });

    test('validateAmount rejects non-numeric input', () {
      expect(TransactionValidator.validateAmount('abc'),
          'Please enter a valid number');
      expect(TransactionValidator.validateAmount('12.34.56'),
          'Please enter a valid number');
      expect(TransactionValidator.validateAmount('EGP 50'),
          'Please enter a valid number');
    });

    test('validateAmount rejects zero or negative amounts', () {
      expect(TransactionValidator.validateAmount('0'),
          'Amount must be greater than 0');
      expect(TransactionValidator.validateAmount('0.00'),
          'Amount must be greater than 0');
      expect(TransactionValidator.validateAmount('-25'),
          'Amount must be greater than 0');
    });

    test('validateAmount rejects oversized amounts', () {
      expect(TransactionValidator.validateAmount('999999999'),
          'Amount is too large');
    });

    test('parseAmount parses cleaned values correctly', () {
      expect(TransactionValidator.parseAmount('1,250.75'), 125075);
      expect(TransactionValidator.parseAmount('50'), 5000);
      expect(TransactionValidator.parseAmount('invalid'), isNull);
      expect(TransactionValidator.parseAmount('-10'), isNull);
    });

    test('validateCategory requires category for expense but not income', () {
      expect(TransactionValidator.validateCategory(null, TxType.expense),
          'Please select a category');
      expect(TransactionValidator.validateCategory('', TxType.expense),
          'Please select a category');
      expect(TransactionValidator.validateCategory('food', TxType.expense),
          isNull);

      expect(
          TransactionValidator.validateCategory(null, TxType.income), isNull);
      expect(TransactionValidator.validateCategory('income', TxType.income),
          isNull);
    });
  });
}
