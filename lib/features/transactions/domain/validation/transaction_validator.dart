import '../../../../core/money/money_units.dart';
import '../entities/tx_type.dart';

abstract final class TransactionValidator {
  static const int maximumAmountMinorUnits = 10000000000;
  static String? validateAmount(String? input) {
    if (input == null || input.trim().isEmpty) return 'Please enter an amount';
    try {
      final amount = MoneyUnits.parseEgp(input);
      if (amount <= 0) return 'Amount must be greater than 0';
      if (amount > maximumAmountMinorUnits) return 'Amount is too large';
      return null;
    } on FormatException {
      return 'Please enter a valid number';
    } on RangeError {
      return 'Amount is too large';
    }
  }

  static int? parseAmount(String? input) {
    if (validateAmount(input) != null) return null;
    return MoneyUnits.parseEgp(input!);
  }

  static String? validateCategory(String? categoryId, TxType type) {
    if (type == TxType.expense &&
        (categoryId == null || categoryId.trim().isEmpty)) {
      return 'Please select a category';
    }
    return null;
  }
}
