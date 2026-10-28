import '../entities/tx_type.dart';

abstract final class TransactionValidator {
  static String? validateAmount(String? input) {
    if (input == null || input.trim().isEmpty) {
      return 'Please enter an amount';
    }
    final sanitized = input.replaceAll(',', '').trim();
    final parsed = double.tryParse(sanitized);
    if (parsed == null) {
      return 'Please enter a valid number';
    }
    if (parsed <= 0) {
      return 'Amount must be greater than 0';
    }
    if (parsed > 100000000) {
      return 'Amount is too large';
    }
    return null;
  }

  static double? parseAmount(String? input) {
    if (validateAmount(input) != null) return null;
    return double.parse(input!.replaceAll(',', '').trim());
  }

  static String? validateCategory(String? categoryId, TxType type) {
    if (type == TxType.expense && (categoryId == null || categoryId.trim().isEmpty)) {
      return 'Please select a category';
    }
    return null;
  }
}

